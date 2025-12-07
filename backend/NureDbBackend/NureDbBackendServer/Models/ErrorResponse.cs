namespace NureDbBackendServer.Models;

public record ErrorResponse(
    string Message,
    string Details
);
