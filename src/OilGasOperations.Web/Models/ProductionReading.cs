namespace OilGasOperations.Web.Models;

/// <summary>
/// Represents a fictional production measurement for a well.
/// </summary>
public sealed class ProductionReading
{
    /// <summary>Gets or sets the local identifier.</summary>
    public int Id { get; set; }

    /// <summary>Gets or sets the associated well identifier.</summary>
    public int WellId { get; set; }

    /// <summary>Gets or sets the fictional well code.</summary>
    public string WellCode { get; set; } = string.Empty;

    /// <summary>Gets or sets the measurement timestamp.</summary>
    public DateTimeOffset RecordedAt { get; set; }

    /// <summary>Gets or sets daily oil production in barrels.</summary>
    public int OilBarrelsPerDay { get; set; }

    /// <summary>Gets or sets daily gas production in thousands of cubic feet.</summary>
    public int GasMcfPerDay { get; set; }

    /// <summary>Gets or sets methane concentration in parts per million.</summary>
    public decimal MethanePpm { get; set; }

    /// <summary>Gets or sets the produced-water percentage.</summary>
    public decimal WaterCutPercent { get; set; }

    /// <summary>Gets or sets tubing pressure in pounds per square inch.</summary>
    public int TubingPressurePsi { get; set; }
}