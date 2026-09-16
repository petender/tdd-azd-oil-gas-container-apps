namespace OilGasOperations.Web.Models;

/// <summary>
/// Represents a fictional field asset in the operating portfolio.
/// </summary>
public sealed class Asset
{
    /// <summary>Gets or sets the local identifier.</summary>
    public int Id { get; set; }

    /// <summary>Gets or sets the operating code.</summary>
    public string Code { get; set; } = string.Empty;

    /// <summary>Gets or sets the display name.</summary>
    public string Name { get; set; } = string.Empty;

    /// <summary>Gets or sets the asset type.</summary>
    public string Type { get; set; } = string.Empty;

    /// <summary>Gets or sets the operating region.</summary>
    public string Region { get; set; } = string.Empty;

    /// <summary>Gets or sets the current operating status.</summary>
    public string Status { get; set; } = string.Empty;

    /// <summary>Gets or sets the rolling availability percentage.</summary>
    public decimal AvailabilityPercent { get; set; }

    /// <summary>Gets or sets the next planned inspection date.</summary>
    public DateOnly NextInspection { get; set; }
}