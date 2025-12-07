namespace NureDbBackendServer.Models;

public record UpdatePriceRequest(
    long ProductId,
    decimal NewPrice
);
