import Foundation
import Testing
@testable import NadaCore

@Suite("Un agente lee tus pestañas por MCP, sin poder hacer otra cosa con el navegador")
struct MCPTests {
    private func reply(
        _ line: String,
        ask: (RemoteRequest) -> RemoteResponse = { _ in RemoteResponse(ok: false, output: "no se esperaba") }
    ) throws -> NSDictionary? {
        try MCP.reply(to: Data(line.utf8), version: "1.2", ask: ask).map {
            #expect(!$0.contains(UInt8(ascii: "\n")))
            return try #require(JSONSerialization.jsonObject(with: $0) as? NSDictionary)
        }
    }

    private func call(_ params: String, ask: (RemoteRequest) -> RemoteResponse) throws -> NSDictionary {
        try #require(try reply(#"{"jsonrpc":"2.0","id":7,"method":"tools/call","params":\#(params)}"#, ask: ask))
    }

    @Test("un cliente anterior a 2026 saluda con initialize y recibe la versión que pidió")
    func greetsOlderClients() throws {
        let answer = try reply(#"{"jsonrpc":"2.0","id":"a","method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{}}}"#)
        #expect(answer?["id"] as? String == "a")
        #expect(answer?.value(forKeyPath: "result.protocolVersion") as? String == "2025-06-18")
        #expect(answer?.value(forKeyPath: "result.serverInfo.name") as? String == "nada")
        #expect(answer?.value(forKeyPath: "result.serverInfo.version") as? String == "1.2")
        #expect(answer?.value(forKeyPath: "result.capabilities.tools") != nil)
    }

    @Test("si saluda con una versión desconocida se le ofrece la última que tenía saludo")
    func offersAKnownVersion() throws {
        let answer = try reply(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"1999-01-01"}}"#)
        #expect(answer?.value(forKeyPath: "result.protocolVersion") as? String == "2025-11-25")
    }

    @Test("un cliente nuevo no saluda: descubre el servidor y dice su versión en cada mensaje")
    func servesNewerClients() throws {
        let meta = #"{"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}}"#
        let found = try reply(#"{"jsonrpc":"2.0","id":1,"method":"server/discover","params":\#(meta)}"#)
        #expect(found?.value(forKeyPath: "result.supportedVersions") as? [String] == ["2026-07-28"])
        #expect(found?.value(forKeyPath: "result.resultType") as? String == "complete")
        #expect(found?.value(forKeyPath: "result.ttlMs") is NSNumber)
        let tools = try reply(#"{"jsonrpc":"2.0","id":2,"method":"tools/list","params":\#(meta)}"#)
        #expect(tools?.value(forKeyPath: "result.cacheScope") as? String == "private")
    }

    @Test("una versión que Nada no habla se rechaza diciendo cuál habla, para que el cliente pueda cambiar")
    func refusesUnknownVersions() throws {
        let answer = try reply(#"{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"2030-01-01"}}}"#)
        #expect(answer?.value(forKeyPath: "error.code") as? Int == -32022)
        #expect(answer?.value(forKeyPath: "error.data.supported") as? [String] == ["2026-07-28"])
        #expect(answer?.value(forKeyPath: "error.data.requested") as? String == "2030-01-01")
    }

    @Test("solo ofrece listar y leer pestañas, y lo declara como lectura")
    func offersOnlyReading() throws {
        let answer = try reply(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#)
        let tools = try #require(answer?.value(forKeyPath: "result.tools") as? [NSDictionary])
        #expect(tools.compactMap { $0["name"] as? String } == ["list_tabs", "read_tab"])
        for tool in tools {
            #expect(tool.value(forKeyPath: "annotations.readOnlyHint") as? Bool == true)
            #expect(tool.value(forKeyPath: "inputSchema.type") as? String == "object")
        }
    }

    @Test("cada herramienta pide a Nada una orden de lectura y devuelve su respuesta")
    func asksNada() throws {
        var asked: [RemoteRequest] = []
        let ask: (RemoteRequest) -> RemoteResponse = { asked.append($0); return RemoteResponse(ok: true, output: "# Hola\n\n\"tú\"") }
        let listed = try call(#"{"name":"list_tabs","arguments":{}}"#, ask: ask)
        _ = try call(#"{"name":"read_tab"}"#, ask: ask)
        _ = try call(#"{"name":"read_tab","arguments":{"tab":2}}"#, ask: ask)
        #expect(asked == [.tabs(json: true), .markdown(tab: nil), .markdown(tab: 2)])
        #expect(asked.allSatisfy(RemoteAccess.read.allows))
        #expect((listed.value(forKeyPath: "result.content") as? [NSDictionary])?.first?["text"] as? String == "# Hola\n\n\"tú\"")
        #expect(listed.value(forKeyPath: "result.isError") as? Bool == false)
    }

    @Test("si Nada no puede, el agente recibe el motivo y puede contarlo o probar otra pestaña")
    func passesOnTheProblem() throws {
        let answer = try call(#"{"name":"read_tab","arguments":{"tab":9}}"#) { _ in RemoteResponse(ok: false, output: "no hay pestaña 9") }
        #expect(answer.value(forKeyPath: "result.isError") as? Bool == true)
        #expect((answer.value(forKeyPath: "result.content") as? [NSDictionary])?.first?["text"] as? String == "no hay pestaña 9")
    }

    @Test("un número de pestaña mal escrito es un error, no una lectura de la pestaña activa", arguments: [#""dos""#, "1.5", "true"])
    func refusesABadTab(tab: String) throws {
        var asked = 0
        let answer = try call(#"{"name":"read_tab","arguments":{"tab":\#(tab)}}"#) { _ in asked += 1; return RemoteResponse(ok: true, output: "") }
        #expect(answer.value(forKeyPath: "result.isError") as? Bool == true)
        #expect(asked == 0)
    }

    @Test("lo que no entiende lo dice con el error del protocolo, y a los avisos no contesta")
    func followsTheProtocol() throws {
        #expect(try reply("esto no es JSON")?.value(forKeyPath: "error.code") as? Int == -32700)
        #expect(try reply("[]")?.value(forKeyPath: "error.code") as? Int == -32600)
        #expect(try reply(#"{"jsonrpc":"2.0","id":1,"method":"resources/list"}"#)?.value(forKeyPath: "error.code") as? Int == -32601)
        #expect(try reply(#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"eval"}}"#)?.value(forKeyPath: "error.code") as? Int == -32602)
        #expect(try reply(#"{"jsonrpc":"2.0","id":1,"method":"ping"}"#)?["result"] != nil)
        #expect(try reply(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#) == nil)
    }
}
