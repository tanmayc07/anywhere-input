import Cocoa

func engineReport(_ id: Int32, _ ptr: UnsafePointer<CChar>?) {
  let message = String(cString: ptr!)
  DispatchQueue.main.async { controller.receive(id, message) }
}

if CommandLine.arguments.contains("--check") {
  runChecks()
  exit(0)
}
let application = NSApplication.shared
let controller = Controller()
application.delegate = controller
controller.launch()
application.run()
