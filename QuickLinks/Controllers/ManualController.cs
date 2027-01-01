using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace QuickLinks.Controllers;

[AllowAnonymous, ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class ManualController(IWebHostEnvironment environment) : Controller
{
    private const string PdfFile = "QuickLinks-Manual-de-uso.pdf";
    private const string PptxFile = "QuickLinks-Manual-de-uso.pptx";

    [HttpGet("/Manual")]
    public IActionResult Index() => View();

    [HttpGet("/Manual/Archivo")]
    public IActionResult Archivo(string? formato, bool descargar = false)
    {
        var isPdf = string.Equals(formato, "pdf", StringComparison.OrdinalIgnoreCase);
        var fileName = isPdf ? PdfFile : PptxFile;
        var path = Path.Combine(environment.ContentRootPath, "Resources", "Manual", fileName);
        if (!System.IO.File.Exists(path))
        {
            return NotFound("El manual no está disponible.");
        }

        if (!isPdf)
        {
            return PhysicalFile(path, "application/vnd.openxmlformats-officedocument.presentationml.presentation", "QuickLinks - Manual de uso.pptx");
        }

        return descargar
            ? PhysicalFile(path, "application/pdf", "QuickLinks - Manual de uso.pdf")
            : PhysicalFile(path, "application/pdf");
    }
}
