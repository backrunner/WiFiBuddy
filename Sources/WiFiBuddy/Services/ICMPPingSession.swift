import Darwin
import Foundation
import os

private let pingLog = Logger(subsystem: "com.alkinum.wifibuddy", category: "Ping")

/// Minimal ICMP echo engine built on unprivileged `SOCK_DGRAM/ICMP`
/// sockets (the same mechanism Apple's SimplePing sample uses), so it
/// works without root. One instance runs one test session on a private
/// queue.
final class ICMPPingSession: @unchecked Sendable {
    enum Result: Sendable {
        case reply(sequence: Int, latencyMs: Double)
        case timeout(sequence: Int)
        case failure(String)
    }

    private enum Constants {
        static let icmpEcho: UInt8 = 8
        static let icmpEchoReply: UInt8 = 0
        static let headerSize = 8
        static let payloadSize = 48
        /// Payload must hold the 8-byte send timestamp; 16 keeps it aligned.
        static let minPayloadSize = 16
        /// 1500-byte MTU minus 20-byte IPv4 header and 8-byte ICMP header.
        static let maxPayloadSize = 1472
    }

    private let queue = DispatchQueue(label: "com.alkinum.wifibuddy.ping", qos: .utility)
    private let lock = NSLock()
    private var socketFD: Int32 = -1
    private var isStopped = false

    /// Resolves `host` (IPv4) and pings it once per `interval` until
    /// `stop()` is called. Every attempt reports exactly one result on
    /// `onResult`, invoked on the session's private queue. `payloadSize`
    /// is the ICMP payload in bytes (without the 8-byte header), clamped
    /// to 16...1472 so the timestamp fits and the packet stays inside a
    /// standard 1500-byte MTU.
    func start(
        host: String,
        interval: TimeInterval = 1.0,
        timeout: TimeInterval = 2.0,
        payloadSize: Int = Constants.payloadSize,
        onResult: @escaping @Sendable (Result) -> Void
    ) {
        queue.async { [self] in
            run(host: host, interval: interval, timeout: timeout, payloadSize: payloadSize, onResult: onResult)
        }
    }

    func stop() {
        lock.lock()
        isStopped = true
        let fd = socketFD
        socketFD = -1
        lock.unlock()
        if fd >= 0 {
            // Wakes a blocked recvfrom with an error, ending the loop.
            shutdown(fd, SHUT_RDWR)
            close(fd)
        }
    }

    private func run(
        host: String,
        interval: TimeInterval,
        timeout: TimeInterval,
        payloadSize: Int,
        onResult: @Sendable (Result) -> Void
    ) {
        let payloadSize = min(max(payloadSize, Constants.minPayloadSize), Constants.maxPayloadSize)
        guard let address = resolveIPv4(host: host) else {
            onResult(.failure(host))
            return
        }

        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
        guard fd >= 0 else {
            pingLog.error("socket failed: errno=\(errno) \(String(cString: strerror(errno)), privacy: .public)")
            onResult(.failure(host))
            return
        }

        var timeval = Darwin.timeval(
            tv_sec: Int(timeout),
            tv_usec: Int32((timeout - TimeInterval(Int(timeout))) * 1_000_000)
        )
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeval, socklen_t(MemoryLayout<Darwin.timeval>.size))

        lock.lock()
        if isStopped {
            lock.unlock()
            close(fd)
            return
        }
        socketFD = fd
        lock.unlock()

        var sequence: UInt16 = 0
        while true {
            lock.lock()
            let stopped = isStopped
            lock.unlock()
            if stopped { break }

            let sendTime = DispatchTime.now().uptimeNanoseconds
            sendEchoWithRetry(fd: fd, address: address, sequence: sequence, sendTime: sendTime, payloadSize: payloadSize)
            let latency = waitForReply(fd: fd, sequence: sequence, sendTime: sendTime)

            lock.lock()
            let stoppedAfterWait = isStopped
            lock.unlock()
            if stoppedAfterWait { break }

            if let latency {
                onResult(.reply(sequence: Int(sequence), latencyMs: latency))
            } else {
                onResult(.timeout(sequence: Int(sequence)))
            }

            sequence &+= 1

            // Pace attempts to `interval`, checking for stop regularly so
            // shutdown stays responsive.
            let deadline = DispatchTime.now() + interval
            while DispatchTime.now() < deadline {
                lock.lock()
                let stopRequested = isStopped
                lock.unlock()
                if stopRequested { break }
                usleep(20_000)
            }
        }

        lock.lock()
        if socketFD == fd { socketFD = -1 }
        lock.unlock()
        close(fd)
    }

    private func resolveIPv4(host: String) -> sockaddr_in? {
        // Keep hints minimal: restrictive socktype/protocol hints make
        // getaddrinfo fail with EAI_BADHINTS on macOS.
        var hints = addrinfo()
        hints.ai_family = AF_INET
        var result: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &result) == 0, let result else {
            return nil
        }
        defer { freeaddrinfo(result) }
        guard let address = result.pointee.ai_addr else { return nil }
        return address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
    }

    /// Sends the echo, retrying briefly when the packet is dropped while the
    /// system resolves the target's link-layer address: the first `sendto` of
    /// a session can fail with EHOSTUNREACH while ARP is still in flight,
    /// which otherwise shows up as a spurious first-packet loss.
    private func sendEchoWithRetry(fd: Int32, address: sockaddr_in, sequence: UInt16, sendTime: UInt64, payloadSize: Int) {
        for attempt in 0..<6 {
            if sendEcho(fd: fd, address: address, sequence: sequence, sendTime: sendTime, payloadSize: payloadSize) {
                return
            }
            lock.lock()
            let stopped = isStopped
            lock.unlock()
            if stopped { return }
            if attempt < 5 { usleep(150_000) }
        }
    }

    private func sendEcho(fd: Int32, address: sockaddr_in, sequence: UInt16, sendTime: UInt64, payloadSize: Int) -> Bool {
        var packet = [UInt8](repeating: 0, count: Constants.headerSize + payloadSize)
        packet[0] = Constants.icmpEcho
        packet[1] = 0
        // Identifier is rewritten by the kernel for SOCK_DGRAM sockets;
        // sequence matching is what correlates replies to attempts.
        packet[4] = 0
        packet[5] = 0
        packet[6] = UInt8(sequence >> 8)
        packet[7] = UInt8(sequence & 0xFF)
        var time = sendTime.bigEndian
        withUnsafeBytes(of: &time) { bytes in
            packet.replaceSubrange(Constants.headerSize..<Constants.headerSize + 8, with: bytes)
        }

        let checksum = icmpChecksum(packet)
        packet[2] = UInt8(checksum >> 8)
        packet[3] = UInt8(checksum & 0xFF)

        var destination = address
        var didLogSendError = false
        var didSend = false
        packet.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return }
            withUnsafePointer(to: &destination) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                    let sent = sendto(fd, base, packet.count, 0, sockaddrPointer, socklen_t(MemoryLayout<sockaddr_in>.size))
                    didSend = sent >= 0
                    if sent < 0, didLogSendError == false {
                        didLogSendError = true
                        pingLog.error("sendto failed: errno=\(errno) \(String(cString: strerror(errno)), privacy: .public)")
                    }
                }
            }
        }
        return didSend
    }

    /// Blocks (bounded by SO_RCVTIMEO) until the reply for `sequence`
    /// arrives; late or foreign packets are drained and ignored.
    private func waitForReply(fd: Int32, sequence: UInt16, sendTime: UInt64) -> Double? {
        var buffer = [UInt8](repeating: 0, count: 1500)

        while true {
            let count = buffer.withUnsafeMutableBytes { bytes in
                recvfrom(fd, bytes.baseAddress, bytes.count, 0, nil, nil)
            }
            if count < 0, errno != EAGAIN, errno != EWOULDBLOCK {
                pingLog.error("recvfrom failed: errno=\(errno) \(String(cString: strerror(errno)), privacy: .public)")
            }
            guard count > 0 else { return nil }

            // macOS delivers the full IPv4 packet on SOCK_DGRAM ICMP
            // sockets — skip the IP header when one is present.
            var offset = 0
            if buffer[0] >> 4 == 4 {
                offset = Int(buffer[0] & 0x0F) * 4
            }
            guard count >= offset + Constants.headerSize + 8 else { continue }

            guard buffer[offset] == Constants.icmpEchoReply else { continue }
            let replySequence = UInt16(buffer[offset + 6]) << 8 | UInt16(buffer[offset + 7])
            guard replySequence == sequence else { continue }

            // RTT comes from the echoed send timestamp so a late read
            // doesn't inflate the measurement.
            let echoed = buffer[(offset + Constants.headerSize)..<(offset + Constants.headerSize + 8)]
                .reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
            let elapsed = DispatchTime.now().uptimeNanoseconds &- echoed
            return Double(elapsed) / 1_000_000
        }
    }

    /// Standard RFC 1071 one's-complement checksum over the whole message.
    private func icmpChecksum(_ bytes: [UInt8]) -> UInt16 {
        var sum: UInt32 = 0
        var index = 0
        while index + 1 < bytes.count {
            sum += (UInt32(bytes[index]) << 8) | UInt32(bytes[index + 1])
            index += 2
        }
        if index < bytes.count {
            sum += UInt32(bytes[index]) << 8
        }
        while (sum >> 16) != 0 {
            sum = (sum & 0xFFFF) + (sum >> 16)
        }
        return ~UInt16(sum & 0xFFFF)
    }
}
