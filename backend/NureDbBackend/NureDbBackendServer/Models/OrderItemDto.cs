using System.Text.Json.Serialization;

namespace NureDbBackendServer.Models;

public record OrderItemDto(
    [property: JsonPropertyName("product_id")] long ProductId,
    [property: JsonPropertyName("quantity")] int Quantity
);
