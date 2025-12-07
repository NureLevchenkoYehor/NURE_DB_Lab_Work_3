using System.Data;
using Dapper;
using Npgsql;
using NureDbBackendServer.Middleware;
using NureDbBackendServer.Models;
using System.Text.Json;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");

builder.Services.AddScoped<IDbConnection>(sp => new NpgsqlConnection(connectionString));

DefaultTypeMap.MatchNamesWithUnderscores = true;

var app = builder.Build();

app.UseMiddleware<DbExceptionMiddleware>();

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseHttpsRedirection();

app.MapGet("/api/products", async (IDbConnection db) =>
{
    var sql = @"
        SELECT 
            p.product_id, 
            p.name, 
            p.price, 
            p.created_at,
            c.category_id,
            c.name as category_name
        FROM products p
        JOIN categories c ON p.category_id = c.category_id
        WHERE p.deleted_at IS NULL
        ORDER BY p.name";

    var products = await db.QueryAsync<ProductDto>(sql);
    return Results.Ok(products);
})
.WithName("GetProducts");

app.MapPost("/api/products/update-price", async (UpdatePriceRequest request, IDbConnection db) =>
{
    var sql = "CALL sp_update_product_price(@ProductId, @NewPrice)";

    await db.ExecuteAsync(sql, new { request.ProductId, request.NewPrice });

    return Results.Ok(new { Message = "Ціну успішно оновлено" });
})
.WithName("UpdateProductPrice");

app.MapPost("/api/products/{id:long}/restore", async (long id, IDbConnection db) =>
{
    var sql = "CALL sp_restore_product(@ProductId)";

    await db.ExecuteAsync(sql, new { ProductId = id });

    return Results.Ok(new { Message = $"Продукт {id} успішно відновлено" });
})
.WithName("RestoreProduct");

app.MapDelete("/api/products/{id:long}", async (long id, IDbConnection db) =>
{
    var sql = "CALL sp_soft_delete_product(@ProductId)";

    await db.ExecuteAsync(sql, new { ProductId = id });

    return Results.Ok(new { Message = $"Продукт {id} успішно видалено (soft delete)" });
})
.WithName("SoftDeleteProduct");

app.MapPost("/api/orders", async (CreateOrderRequest request, IDbConnection db) =>
{
    var jsonItems = JsonSerializer.Serialize(request.Items);

    var sql = "CALL sp_create_full_order(@CustomerId, @Items::jsonb)";

    var p = new DynamicParameters();
    p.Add("CustomerId", request.CustomerId);
    p.Add("Items", jsonItems);

    await db.ExecuteAsync(sql, p);

    return Results.Ok(new { Message = "Замовлення успішно створено" });
})
.WithName("CreateOrder");

app.MapGet("/api/analytics/customer-ltv/{customerId:long}", async (long customerId, IDbConnection db) =>
{
    var sql = "SELECT fn_get_customer_ltv(@customerId)";

    var ltv = await db.ExecuteScalarAsync<decimal>(sql, new { customerId });

    return Results.Ok(new { CustomerId = customerId, LifetimeValue = ltv });
})
.WithName("GetCustomerLTV");

app.MapGet("/api/analytics/monthly-report", async (int year, int month, IDbConnection db) =>
{
    var sql = "SELECT * FROM fn_get_monthly_revenue_report(@year, @month)";

    var report = await db.QueryAsync<MonthlyReportItem>(sql, new { year, month });

    return Results.Ok(report);
})
.WithName("GetMonthlyReport");

app.Run();