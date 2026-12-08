// SPDX-License-Identifier: GPL-3.0-or-later

void main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/markdown/plain", () => {
        var processor = MarkdownProcessor.get_default ();
        assert (processor.markup_string (" \t\n") == " \t\n");
        assert (processor.markup_string ("Я & <ты>") == "Я &amp; &lt;ты&gt;");
        assert (processor.markup_string ("до **выделение** после") == "до <b>выделение</b> после");
    });

    Test.add_func ("/markdown/overlapping", () => {
        var content = "[**ссылка**](https://example.org/) `**код**` ***_текст_***";
        var expected = "<a href=\"https://example.org/\">**ссылка**</a> <tt>**код**</tt> <i><b><u>текст</u></b></i>";
        assert (MarkdownProcessor.get_default ().markup_string (content) == expected);
    });

    Test.add_func ("/markdown/disjoint", () => {
        var content = "**🐱**`код` person@example.org https://example.org/path";
        var expected = "<b>🐱</b><tt>код</tt> <a href=\"mailto:person@example.org\">person@example.org</a> " +
                       "<a href=\"https://example.org/path\">https://example.org/path</a>";
        assert (MarkdownProcessor.get_default ().markup_string (content) == expected);
    });

    Test.add_func ("/markdown/many-matches", () => {
        var content = new StringBuilder ();
        var expected = new StringBuilder ();
        for (int i = 0; i < 256; i++) {
            content.append ("_подчёркивание_ **жирный**\n");
            expected.append ("<u>подчёркивание</u> <b>жирный</b>\n");
        }
        assert (MarkdownProcessor.get_default ().markup_string (content.str) == expected.str);
    });

    Test.add_func ("/markdown/repeated-formatting", () => {
        var processor = MarkdownProcessor.get_default ();
        for (int i = 0; i < 64; i++) {
            assert (processor.markup_string ("**жирный** *курсив* _подчёркнутый_") == "<b>жирный</b> <i>курсив</i> <u>подчёркнутый</u>");
        }
    });

    Test.run ();
}
