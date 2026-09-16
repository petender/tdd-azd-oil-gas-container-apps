using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages.Wells;

/// <summary>
/// Presents one fictional well.
/// </summary>
public sealed class DetailsModel(SampleDataService dataService) : PageModel
{
    /// <summary>Gets the selected well.</summary>
    public Well Well { get; private set; } = null!;

    /// <summary>Loads the selected well.</summary>
    public async Task<IActionResult> OnGetAsync(int id, CancellationToken cancellationToken)
    {
        var well = await dataService.GetWellAsync(id, cancellationToken);
        if (well is null)
        {
            return NotFound();
        }

        Well = well;
        return Page();
    }
}