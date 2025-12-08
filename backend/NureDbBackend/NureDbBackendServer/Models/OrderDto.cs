namespace NureDbBackendServer.Models;

public class OrderDto
{
    public long OrderId { get; set; }
    public long CustomerId { get; set; }
    public string CustomerName { get; set; } = string.Empty;
    public DateOnly OrderDate { get; set; }
    public decimal TotalAmount { get; set; }

    public List<OrderDetailDto> Items { get; set; } = [];
}
