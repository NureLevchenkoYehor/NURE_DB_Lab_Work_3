namespace NureDbBackendServer.Models;

public class MonthlyReportItem
{
    public DateOnly ReportDate { get; set; }
    public int OrderCount { get; set; }
    public decimal DailyRevenue { get; set; }
}
