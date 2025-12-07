using System.Net;
using Npgsql;
using NureDbBackendServer.Models;

namespace NureDbBackendServer.Middleware;

public class DbExceptionMiddleware
{
    private readonly RequestDelegate _next;
    private readonly ILogger<DbExceptionMiddleware> _logger;

    public DbExceptionMiddleware(RequestDelegate next, ILogger<DbExceptionMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    public async Task InvokeAsync(HttpContext context)
    {
        try
        {
            await _next(context);
        }
        catch (PostgresException ex)
        {
            _logger.LogWarning(ex, "Помилка бази даних: {Message}", ex.MessageText);

            context.Response.ContentType = "application/json";
            context.Response.StatusCode = (int)HttpStatusCode.BadRequest;

            var response = new ErrorResponse(
                Message: "Помилка бізнес-логіки бази даних",
                Details: ex.MessageText
            );

            await context.Response.WriteAsJsonAsync(response);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Невідома помилка");

            context.Response.ContentType = "application/json";
            context.Response.StatusCode = (int)HttpStatusCode.InternalServerError;

            await context.Response.WriteAsJsonAsync(new ErrorResponse("Внутрішня помилка сервера", ex.Message));
        }
    }
}