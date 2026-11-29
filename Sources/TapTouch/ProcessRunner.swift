import Foundation

/// Startet einen Systembefehl und wartet höchstens eine feste Zeit auf ihn. Nie auf dem Main-Thread.
enum ProcessRunner {
    struct Outcome {
        let status: Int32
        let output: Data
        let errorOutput: Data
        /// Der Befehl hat nicht rechtzeitig geendet und wurde beendet.
        let timedOut: Bool
        /// Der Befehl ist von selbst abgestürzt.
        let crashed: Bool
    }

    /// Wirft, wenn sich der Befehl nicht starten lässt. Kehrt spätestens kurz nach `timeout`
    /// zurück, auch wenn der Befehl das Beenden ignoriert oder ein Kindprozess die Ausgabe offen hält.
    static func run(_ executable: URL, _ arguments: [String], timeout: TimeInterval) throws -> Outcome {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        let output = Collector()
        let errors = Collector()
        process.standardOutput = output.pipe
        process.standardError = errors.pipe
        process.standardInput = FileHandle.nullDevice
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        try process.run()

        var timedOut = false
        if exited.wait(timeout: .now() + timeout) == .timedOut {
            timedOut = true
            process.terminate()
            // Ignoriert er das, hilft nur noch das harte Beenden.
            if exited.wait(timeout: .now() + 1) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                exited.wait()
            }
        }
        return Outcome(status: process.terminationStatus, output: output.finish(), errorOutput: errors.finish(),
                       timedOut: timedOut, crashed: !timedOut && process.terminationReason == .uncaughtSignal)
    }

    /// Sammelt die Ausgabe nebenher, damit ein voller Puffer den Befehl nicht aufhält, und
    /// wartet am Ende nicht auf ein Dateiende, das ein Kindprozess verhindern könnte.
    private final class Collector: @unchecked Sendable {
        let pipe = Pipe()
        private var data = Data()
        private let lock = NSLock()

        init() {
            pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let chunk = handle.availableData
                guard let self, !chunk.isEmpty else { return }
                self.lock.lock()
                self.data.append(chunk)
                self.lock.unlock()
            }
        }

        /// Nach dem Ende des Befehls: den Rest holen, ohne zu blockieren.
        func finish() -> Data {
            let handle = pipe.fileHandleForReading
            handle.readabilityHandler = nil
            let descriptor = handle.fileDescriptor
            _ = fcntl(descriptor, F_SETFL, fcntl(descriptor, F_GETFL) | O_NONBLOCK)
            lock.lock()
            defer { lock.unlock() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            while true {
                let count = read(descriptor, &buffer, buffer.count)
                guard count > 0 else { break }
                data.append(buffer, count: count)
            }
            return data
        }
    }
}
