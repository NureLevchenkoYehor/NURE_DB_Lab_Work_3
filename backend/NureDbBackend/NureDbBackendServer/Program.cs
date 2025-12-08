using System.Data;
using Dapper;
using Npgsql;
using NureDbBackendServer.Middleware;
using NureDbBackendServer.Models;
using System.Text.Json;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowAll",
        policy =>
        {
            policy.AllowAnyOrigin()
                  .AllowAnyMethod()
                  .AllowAnyHeader();
        });
});

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");

builder.Services.AddScoped<IDbConnection>(sp => new NpgsqlConnection(connectionString));

DefaultTypeMap.MatchNamesWithUnderscores = true;

var app = builder.Build();

app.UseCors("AllowAll");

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
            p.updated_at,
            p.deleted_at,
            c.category_id,
            c.name as category_name
        FROM products p
        JOIN categories c ON p.category_id = c.category_id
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

app.MapGet("/api/customers", async (IDbConnection db) =>
{
    var sql = @"
        SELECT 
            c.customer_id,
            c.first_name, 
            c.last_name, 
            c.email,
            fn_get_customer_ltv(c.customer_id) as ltv
        FROM customers c
        WHERE c.deleted_at IS NULL
        ORDER BY c.last_name, c.first_name";

    var customers = await db.QueryAsync<CustomerDto>(sql);
    return Results.Ok(customers);
})
.WithName("GetCustomers");

app.MapGet("/api/orders", async (IDbConnection db) =>
{
    var sql = @"
        SELECT 
            o.order_id,
            o.customer_id,
            o.order_date,
            o.total_amount,
            (c.first_name || ' ' || c.last_name) as customer_name,
            p.name as product_name,
            od.quantity,
            od.price_at_purchase
        FROM orders o
        JOIN customers c ON o.customer_id = c.customer_id
        JOIN order_details od ON o.order_id = od.order_id
        JOIN products p ON od.product_id = p.product_id
        ORDER BY o.order_date DESC, o.order_id DESC";

    var orderDict = new Dictionary<long, OrderDto>();

    await db.QueryAsync<OrderDto, OrderDetailDto, OrderDto>(
        sql,
        (order, detail) =>
        {
            if (!orderDict.TryGetValue(order.OrderId, out var currentOrder))
            {
                currentOrder = order;
                currentOrder.Items = [];
                orderDict.Add(currentOrder.OrderId, currentOrder);
            }

            if (detail != null)
            {
                currentOrder.Items.Add(detail);
            }

            return currentOrder;
        },
        splitOn: "product_name"
    );

    return Results.Ok(orderDict.Values);
})
.WithName("GetOrders");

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