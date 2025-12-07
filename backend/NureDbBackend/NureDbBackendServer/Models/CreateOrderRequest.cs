namespace NureDbBackendServer.Models;

public record CreateOrderRequest(
    long CustomerId,
    List<OrderItemDto> Items
);
