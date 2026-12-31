public enum PageEdits {
    public static let message = "nadaEdited"

    public static let script = """
    (() => {
      let edited = false;
      const report = () => webkit.messageHandlers.\(message).postMessage("");
      addEventListener("input", (event) => {
        if (edited || !event.isTrusted) return;
        edited = true;
        report();
      }, true);
      addEventListener("pageshow", (event) => event.persisted && edited && report());
    })();
    """
}
