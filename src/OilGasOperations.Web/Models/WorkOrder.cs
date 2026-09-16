namespace OilGasOperations.Web.Models;

/// <summary>
/// Represents fictional maintenance work scheduled for a field asset.
/// </summary>
public sealed class WorkOrder
{
    /// <summary>Gets or sets the local identifier.</summary>
    public int Id { get; set; }

    /// <summary>Gets or sets the associated asset code.</summary>
    public string AssetCode { get; set; } = string.Empty;

    /// <summary>Gets or sets the work title.</summary>
    public string Title { get; set; } = string.Empty;

    /// <summary>Gets or sets the responsible discipline.</summary>
    public string Discipline { get; set; } = string.Empty;

    /// <summary>Gets or sets the execution priority.</summary>
    public string Priority { get; set; } = string.Empty;

    /// <summary>Gets or sets the current work status.</summary>
    public string Status { get; set; } = string.Empty;

    /// <summary>Gets or sets the required completion date.</summary>
    public DateOnly DueDate { get; set; }
}