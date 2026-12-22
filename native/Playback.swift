import Foundation
import Darwin

let base = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/MyGo Music")
let socketURL = base.appendingPathComponent("agents.sock")
let dataDir = base.appendingPathComponent("plugin-data/global-hotkeys")
let configURL = dataDir.appendingPathComponent("bindings.json")
let defaults = ["toggle":"Ctrl+Alt+Cmd+Space","previous":"Ctrl+Alt+Cmd+Left","next":"Ctrl+Alt+Cmd+Right"]
let queue = DispatchQueue(label:"MyGo.hotkeys")
enum Failure: Error { case unavailable, refused }
func sendAction(_ action:String) throws {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(socketURL.path.utf8) + [0]
    guard bytes.count <= MemoryLayout.size(ofValue:address.sun_path) else {throw Failure.unavailable}
    withUnsafeMutableBytes(of:&address.sun_path) { $0.copyBytes(from:bytes) }
    let fd = socket(AF_UNIX,SOCK_STREAM,0)
    guard fd >= 0 else {throw Failure.unavailable}
    defer {close(fd)}
    var timeout = timeval(tv_sec:3,tv_usec:0)
    var one:Int32 = 1
    setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&one,4)
    setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd,SOL_SOCKET,SO_SNDTIMEO,&timeout,socklen_t(MemoryLayout<timeval>.size))
    let ok = withUnsafePointer(to:&address) { ptr in
        ptr.withMemoryRebound(to:sockaddr.self,capacity:1){connect(fd,$0,socklen_t(MemoryLayout<sockaddr_un>.size))}
    }
    guard ok == 0 else {throw Failure.unavailable}
    var buffer = Data()
    func rpc(_ method:String,_ params:[String:Any],_ id:Int?) throws {
        var msg:[String:Any] = ["jsonrpc":"2.0","method":method,"params":params]
        if let id {msg["id"] = id}
        let payload = try JSONSerialization.data(withJSONObject:msg) + Data([10])
        try payload.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let n = write(fd,raw.baseAddress!.advanced(by:offset),raw.count-offset)
                guard n>0 else {throw Failure.unavailable}
                offset += n
            }
        }
        guard let id else {return}
        var chunk = [UInt8](repeating:0,count:4096)
        while true {
            if let end = buffer.firstIndex(of:10) {
                let line = buffer.prefix(upTo:end)
                buffer.removeSubrange(...end)
                guard let response = try JSONSerialization.jsonObject(with:line) as? [String:Any],response["id"] as? Int == id else {continue}
                guard let result = response["result"] as? [String:Any], result["isError"] as? Bool != true else {throw Failure.refused}
                return
            }
            let n = read(fd,&chunk,4096)
            guard n>0,buffer.count<2097152 else {throw Failure.unavailable}
            buffer.append(contentsOf:chunk.prefix(n))
        }
    }
    try rpc("initialize",["protocolVersion":"2025-06-18","capabilities":[String:String](),"clientInfo":["name":"MyGo Hotkeys","version":"0.4.0"]],1)
    try rpc("notifications/initialized",[:],nil)
    try rpc("tools/call",["name":"control_playback","arguments":["action":action]],2)
}
