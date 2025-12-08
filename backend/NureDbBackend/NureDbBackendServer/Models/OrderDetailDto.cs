namespace NureDbBackendServer.Models;

public class OrderDetailDto
{
    public string ProductName { get; set; } = string.Empty;
    public int Quantity { get; set; }
    public decimal PriceAtPurchase { get; set; }
}
