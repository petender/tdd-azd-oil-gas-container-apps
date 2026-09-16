namespace OilGasOperations.Web.Models;

/// <summary>
/// Represents a fictional producing well in the operating portfolio.
/// </summary>
public sealed class Well
{
    /// <summary>Gets or sets the local identifier.</summary>
    public int Id { get; set; }

    /// <summary>Gets or sets the fictional asset identifier.</summary>
    public string AssetIdentifier { get; set; } = string.Empty;

    /// <summary>Gets or sets the well name.</summary>
    public string Name { get; set; } = string.Empty;

    /// <summary>Gets or sets the field containing the well.</summary>
    public string FieldName { get; set; } = string.Empty;

    /// <summary>Gets or sets the completion type.</summary>
    public string WellType { get; set; } = string.Empty;

    /// <summary>Gets or sets the current operating status.</summary>
    public string Status { get; set; } = string.Empty;

    /// <summary>Gets or sets the measured depth in metres.</summary>
    public int DepthMeters { get; set; }

    /// <summary>Gets or sets the current wellhead pressure in pounds per square inch.</summary>
    public int WellheadPressurePsi { get; set; }

    /// <summary>Gets or sets the next planned integrity inspection date.</summary>
    public DateOnly NextInspection { get; set; }
}