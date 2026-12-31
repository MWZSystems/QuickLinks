using System.Text.RegularExpressions;
using MWZSystem.Ui;

namespace QuickLinks.Tests;

/// <summary>Diseño moderno (2026-12-30): plantilla común, identidad QuickLinks, menú plegable y tablas legibles.</summary>
public sealed class ModernDesignTests
{
    private static readonly string Web = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "../../../../QuickLinks"));
    private static string Read(string path) => File.ReadAllText(Path.Combine(Web, path));

    [Fact]
    public void UsesLatestMwzSystemUi() =>
        Assert.True(typeof(MwzShell).Assembly.GetName().Version >= new Version(1, 15, 1, 0));

    [Fact]
    public void CommonTemplateAndIdentityLoadFirstInBothLayouts()
    {
        foreach (var layoutPath in new[] { "Views/Shared/_Layout.cshtml", "Views/Shared/_AdminLayout.cshtml" })
        {
            var layout = Read(layoutPath);
            var moderno = layout.IndexOf("mwz-moderno.css", StringComparison.Ordinal);
            var identidad = layout.IndexOf("identidad.css", StringComparison.Ordinal);
            var site = layout.IndexOf("site.css", StringComparison.Ordinal);
            Assert.True(moderno > 0 && identidad > moderno && site > identidad, $"{layoutPath} debe cargar mwz-moderno e identidad antes de site.css.");
        }
        Assert.Contains("MwzNavigation.SideCompact", Read("Views/Shared/_AdminLayout.cshtml"));
        Assert.True(File.Exists(Path.Combine(Web, "wwwroot/css/mwz-moderno.css")));
        Assert.True(File.Exists(Path.Combine(Web, "wwwroot/css/identidad.css")));
    }

    [Fact]
    public void AdminTablesSupportColumnsFullScreenAndPhoneCards()
    {
        var js = Read("wwwroot/js/listas.js");
        foreach (var piece in new[] { "tabla-marco", "tabla-fija", "tabla-fichas", "quicklinks-columnas:", "setAttribute(\"role\", \"table\")", "lista-ampliada" })
            Assert.Contains(piece, js);

        var css = Read("wwwroot/css/admin.css");
        var match = Regex.Match(css, @"\.lista-ampliada\s*\{[^}]*z-index:\s*(\d+)[^}]*background:\s*var\(--bs-body-bg\)");
        Assert.True(match.Success, ".lista-ampliada debe definir z-index y fondo propio fuera de media queries.");
        Assert.InRange(int.Parse(match.Groups[1].Value), 1021, 1034);

        var search = Read("Views/Shared/Admin/_SearchBar.cshtml");
        var find = search.IndexOf("Buscar</button>", StringComparison.Ordinal);
        Assert.True(find > 0 && find < search.IndexOf("Limpiar</a>", StringComparison.Ordinal));
    }
}
