namespace NureDbBackendServer.Models;

public class MonthlyReportItem
{
    public DateTime ReportDate { get; set; }
    public int OrderCount { get; set; }
    public decimal DailyRevenue { get; set; }
}
