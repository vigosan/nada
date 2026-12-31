import Foundation
import Testing
import WebKit
@testable import NadaCore

@MainActor
@Suite("Una página sale como Markdown, para guardarla en las notas o dársela a un agente sin perder títulos ni enlaces", .serialized)
struct MarkdownTests {
    func markdown(_ body: String, title: String = "Prueba") async throws -> String {
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        webView.loadHTMLString("<!doctype html><title>\(title)</title><body>\(body)</body>", baseURL: URL(string: "https://example.com/blog/leer")!)
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        let result = try await webView.callAsyncJavaScript("return " + Markdown.script, contentWorld: .defaultClient)
        return try #require(result as? String)
    }

    func content(_ body: String) async throws -> String {
        let text = try await markdown(body)
        let head = "# Prueba\n\n<https://example.com/blog/leer>\n\n"
        #expect(text.hasPrefix(head))
        return String(text.dropFirst(head.count))
    }

    @Test("empieza por el título y la dirección, para saber de dónde salió lo guardado")
    func startsWithItsSource() async throws {
        #expect(try await markdown("<p>Hola</p>") == "# Prueba\n\n<https://example.com/blog/leer>\n\nHola")
    }

    @Test("de un artículo sale el artículo, sin el menú ni los anuncios de alrededor")
    func keepsOnlyTheArticle() async throws {
        let text = try await markdown(ReaderTests.article)
        #expect(text.contains("Párrafo 7 con [una nota](https://example.com/blog/leer#nota7)."))
        #expect(!text.contains("Contacto"))
        #expect(!text.contains("Anuncio"))
    }

    @Test("una página que no es un artículo sale entera, porque un panel o un listado también se quiere leer")
    func fallsBackToTheWholePage() async throws {
        #expect(try await content("<h2>Pedidos</h2><div>Tres <b>pendientes</b></div>") == "## Pedidos\n\nTres **pendientes**")
    }

    @Test("lo que la página esconde no sale: quien lee el Markdown debe ver lo mismo que quien mira la pantalla")
    func leavesOutWhatIsHidden() async throws {
        let hidden = "<style>.x{display:none}</style><p class=x>secreto</p><p style='visibility:hidden'>invisible</p><script>1</script><p>Visible</p>"
        #expect(try await content(hidden) == "Visible")
    }

    @Test("los enlaces salen completos, porque fuera de la página uno relativo no lleva a ningún sitio")
    func resolvesLinks() async throws {
        #expect(try await content("<p>Ve a <a href='../ayuda_(es)'> la ayuda </a>.</p>") == "Ve a [la ayuda](https://example.com/ayuda_%28es%29) .")
        #expect(try await content("<p><a href='javascript:alert(1)'>Pulsa</a></p>") == "Pulsa")
        #expect(try await content("<a href='/a'><h3>Título</h3><p>Resumen</p></a>") == "[Título Resumen](https://example.com/a)")
        #expect(try await content("<p><img src='/f.png' alt='Foto'><img src='data:image/png;base64,AA'></p>") == "![Foto](https://example.com/f.png)")
    }

    @Test("las listas conservan su orden y sus niveles")
    func writesLists() async throws {
        #expect(try await content("<ul><li>uno<ul><li>dentro</li></ul></li><li>dos</li></ul>") == "- uno\n  - dentro\n- dos")
        #expect(try await content("<ol start=3><li>tres</li><li>cuatro</li></ol>") == "3. tres\n4. cuatro")
    }

    @Test("el código sale tal cual, con sus espacios y su lenguaje, para poder copiarlo")
    func writesCode() async throws {
        #expect(try await content("<pre><code class='language-swift'>if a {\n    b * c\n}\n</code></pre>") == "```swift\nif a {\n    b * c\n}\n```")
        #expect(try await content("<p>Usa <code>a*b</code></p>") == "Usa `a*b`")
    }

    @Test("las citas y las tablas de datos siguen siendo citas y tablas")
    func writesQuotesAndTables() async throws {
        #expect(try await content("<blockquote><p>uno</p><p>dos</p></blockquote>") == "> uno\n>\n> dos")
        #expect(try await content("<table><tr><th>Mes</th><th>Total</th></tr><tr><td>Ene</td><td>1|2</td></tr></table>") == "| Mes | Total |\n| --- | --- |\n| Ene | 1\\|2 |")
        #expect(try await content("<table><tr><td>uno</td><td>dos</td></tr></table>") == "uno dos")
    }

    @Test("los signos que el texto ya traía no se convierten en formato")
    func escapesTheText() async throws {
        #expect(try await content("<p>2 * 3 * 4 [x] snake_case</p>") == "2 \\* 3 \\* 4 \\[x\\] snake_case")
        #expect(try await content("<p># no es un título</p><p>1. no es lista</p>") == "\\# no es un título\n\n1\\. no es lista")
    }

    @Test("un salto de línea se queda en el párrafo y dos empiezan otro")
    func keepsLineBreaks() async throws {
        #expect(try await content("<p>uno<br>dos<br><br>tres</p>") == "uno  \ndos\n\ntres")
    }
}
