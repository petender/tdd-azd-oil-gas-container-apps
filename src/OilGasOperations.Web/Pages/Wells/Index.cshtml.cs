using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages.Wells;

/// <summary>
/// Presents the fictional well register.
/// </summary>
public sealed class IndexModel(SampleDataService dataService) : PageModel
{
    /// <summary>Gets the wells shown on the page.</summary>
    public IReadOnlyList<Well> Wells { get; private set; } = [];

    /// <summary>Loads the well register.</summary>
    public async Task OnGetAsync(CancellationToken cancellationToken) =>
        Wells = await dataService.GetWellsAsync(cancellationToken);
}