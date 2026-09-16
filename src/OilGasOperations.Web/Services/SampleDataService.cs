using System.Text.Json;
using OilGasOperations.Web.Models;

namespace OilGasOperations.Web.Services;

/// <summary>
/// Loads fictional operating data from JSON files on first use.
/// </summary>
public sealed class SampleDataService(IWebHostEnvironment environment, ILogger<SampleDataService> logger)
{
    private static readonly JsonSerializerOptions SerializerOptions = new()
    {
        PropertyNameCaseInsensitive = true
    };

    private readonly Lazy<Task<IReadOnlyList<Well>>> wells =
        new(() => LoadAsync<Well>(environment, logger, "wells.json", CancellationToken.None));
    private readonly Lazy<Task<IReadOnlyList<ProductionReading>>> readings =
        new(() => LoadAsync<ProductionReading>(environment, logger, "productionReadings.json", CancellationToken.None));
    private readonly Lazy<Task<IReadOnlyList<MaintenanceWorkOrder>>> workOrders =
        new(() => LoadAsync<MaintenanceWorkOrder>(environment, logger, "maintenanceWorkOrders.json", CancellationToken.None));

    /// <summary>Gets the fictional well portfolio.</summary>
    public Task<IReadOnlyList<Well>> GetWellsAsync(CancellationToken cancellationToken = default) =>
        wells.Value.WaitAsync(cancellationToken);

    /// <summary>Gets the latest fictional production measurements.</summary>
    public Task<IReadOnlyList<ProductionReading>> GetProductionReadingsAsync(
        CancellationToken cancellationToken = default) => readings.Value.WaitAsync(cancellationToken);

    /// <summary>Gets the fictional maintenance queue.</summary>
    public Task<IReadOnlyList<MaintenanceWorkOrder>> GetMaintenanceWorkOrdersAsync(
        CancellationToken cancellationToken = default) =>
        workOrders.Value.WaitAsync(cancellationToken);

    /// <summary>Gets a fictional well by its local identifier.</summary>
    public async Task<Well?> GetWellAsync(int id, CancellationToken cancellationToken = default) =>
        (await GetWellsAsync(cancellationToken)).SingleOrDefault(well => well.Id == id);

    /// <summary>Gets a fictional production reading by its local identifier.</summary>
    public async Task<ProductionReading?> GetProductionReadingAsync(
        int id,
        CancellationToken cancellationToken = default) =>
        (await GetProductionReadingsAsync(cancellationToken)).SingleOrDefault(reading => reading.Id == id);

    /// <summary>Gets a fictional maintenance work order by its local identifier.</summary>
    public async Task<MaintenanceWorkOrder?> GetMaintenanceWorkOrderAsync(
        int id,
        CancellationToken cancellationToken = default) =>
        (await GetMaintenanceWorkOrdersAsync(cancellationToken)).SingleOrDefault(order => order.Id == id);

    private static async Task<IReadOnlyList<T>> LoadAsync<T>(
        IWebHostEnvironment environment,
        ILogger logger,
        string fileName,
        CancellationToken cancellationToken)
    {
        var path = Path.Combine(environment.ContentRootPath, "SeedData", fileName);
        if (!File.Exists(path))
        {
            logger.LogWarning("Seed data file {SeedDataFile} was not found", path);
            return [];
        }

        await using var stream = File.OpenRead(path);
        return await JsonSerializer.DeserializeAsync<List<T>>(stream, SerializerOptions, cancellationToken) ?? [];
    }
}