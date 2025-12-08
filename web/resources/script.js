const API_URL = 'http://localhost:5046/api';

let currentEditingId = null;
let newOrderItems = [];

async function loadProducts() {
    try {
        const res = await fetch(`${API_URL}/products`);
        if (!res.ok) throw new Error('Помилка завантаження');
        const products = await res.json();

        const tbody = document.querySelector('#productsTable tbody');
        tbody.innerHTML = '';

        products.forEach(p => {
            let row = `
                        <tr>
                            <td>${p.productId}</td>
                            <td>Створено: ${extractTime(p.createdAt)}<br>
                            Оновлено: ${extractTime(p.updatedAt)}<br>Видалено: ${extractTime(p.deletedAt) || '-'}</td>
                            <td>${p.name}</td>
                            <td>${p.categoryName}</td>
                            <td>
                                <p>${p.price} грн. <button class="btn btn-primary" onclick="openEditModal(${p.productId}, ${p.price})"">✏️</button> </p>
                            </td>
                    `;
            if (p.deletedAt === undefined || p.deletedAt === null) {
                row += `
                            <td>
                                <button class="btn btn-danger" onclick="deleteProduct(${p.productId})">Видалити</button>
                            </td>
                        </tr>
                `;
            } else {
                row += `
                            <td>
                                <button class="btn btn-primary" onclick="restoreProduct(${p.productId})">Відновити</button>
                                <button class="btn btn-danger" onclick="deleteProduct(${p.productId})">Видалити повністю</button>
                            </td>
                        </tr>
                `;
            }

            tbody.innerHTML += row;
        });
    } catch (err) {
        console.error(err);
        alert('Не вдалося завантажити товари. Можливо варто запустити сервер....');
    }
}

function openEditModal(id, currentPrice) {
    currentEditingId = id;
    document.getElementById('modalOldPrice').value = currentPrice;
    document.getElementById('modalNewPrice').value = '';
    document.getElementById('editModal').style.display = 'block';
    document.getElementById('modalNewPrice').focus();
}

function closeEditModal() {
    document.getElementById('editModal').style.display = 'none';
    currentEditingId = null;
}

async function submitPriceUpdate() {
    const newPrice = document.getElementById('modalNewPrice').value;

    if (!currentEditingId || !newPrice) {
        alert("Введіть нову ціну!");
        return;
    }

    try {
        const res = await fetch(`${API_URL}/products/update-price`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                productId: parseInt(currentEditingId),
                newPrice: parseFloat(newPrice)
            })
        });

        const data = await res.json();
        if (!res.ok) throw new Error(data.details || 'Помилка оновлення');

        showStatus(data.message, 'success');
        closeEditModal();
        loadProducts();
    } catch (err) {
        alert("Помилка: " + err.message);
    }
}

async function deleteProduct(id) {
    if (!confirm(`Видалити товар ID: ${id}?`)) return;

    try {
        const res = await fetch(`${API_URL}/products/${id}`, { method: 'DELETE' });
        const data = await res.json();

        if (!res.ok) throw new Error(data.details || 'Помилка');

        showStatus(data.message, 'success');
        loadProducts();
    } catch (err) {
        showStatus(err.message, 'error');
    }
}

async function restoreProduct(id) {
    try {
        const res = await fetch(`${API_URL}/products/${id}/restore`, { method: 'POST' });
        const data = await res.json();

        if (!res.ok) throw new Error(data.details || 'Помилка');

        showStatus(data.message, 'success');
        loadProducts();
    } catch (err) {
        showStatus(err.message, 'error');
    }
}

async function updatePrice() {
    const id = document.getElementById('updId').value;
    const price = document.getElementById('updPrice').value;

    if (!id || !price) return;

    try {
        const res = await fetch(`${API_URL}/products/update-price`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ productId: parseInt(id), newPrice: parseFloat(price) })
        });

        const data = await res.json();
        if (!res.ok) throw new Error(data.details || 'Помилка');

        showStatus(data.message, 'success');
        loadProducts();
    } catch (err) {
        showStatus(err.message, 'error');
    }
}

async function loadCustomers() {
    try {
        const res = await fetch(`${API_URL}/customers`);
        if (!res.ok) throw new Error('Помилка завантаження');
        const products = await res.json();

        const tbody = document.querySelector('#customersTable tbody');
        tbody.innerHTML = '';

        products.forEach(c => {
            let row = `
                        <tr>
                            <td>${c.customerId}</td>
                            <td>${c.firstName}</td>
                            <td>${c.lastName}</td>
                            <td>${c.email}</td>
                            <td>${c.ltv}</td>
                        </tr>
                    `;
            tbody.innerHTML += row;
        });
    } catch (err) {
        console.error(err);
        alert('Не вдалося завантажити товари. Можливо варто запустити сервер....');
    }
}

function extractTime(iso) {
    if (iso === null || iso === undefined) {
        return iso
    }

    const d = new Date(iso);

    const hh = String(d.getUTCHours()).padStart(2, "0");
    const mm = String(d.getUTCMinutes()).padStart(2, "0");
    const ss = String(d.getUTCSeconds()).padStart(2, "0");

    const time = `${hh}:${mm}:${ss}`;

    return time;
}

function extractDate(iso) {
    if (!iso) return '-';
    const d = new Date(iso);
    return d.toLocaleDateString('uk-UA');
}

function showStatus(msg, type) {
    const el = document.getElementById('statusMessage');
    el.innerText = msg;
    el.classList.remove('success', 'error', 'info');
    if (type) el.classList.add(type);
    el.classList.add('visible');
    setTimeout(() => {
        el.classList.remove('visible');
        setTimeout(() => {
            el.innerText = '';
        }, 250);
    }, 5000);
}

async function loadOrders() {
    try {
        const res = await fetch(`${API_URL}/orders`);
        if (!res.ok) throw new Error('Помилка завантаження');
        const orders = await res.json();

        const tbody = document.querySelector('#ordersTable tbody');
        tbody.innerHTML = '';

        orders.forEach(o => {
            const itemsList = o.items.map(i => `${i.productName} (x${i.quantity})`).join(', ');

            const row = `
                <tr>
                    <td>${o.orderId}</td>
                    <td>${extractDate(o.orderDate)}</td>
                    <td>${o.customerName} (ID: ${o.customerId})</td>
                    <td>${itemsList}</td>
                    <td><b>${o.totalAmount} грн.</b></td>
                </tr>`;
            tbody.innerHTML += row;
        });
    } catch (err) {
        console.error(err);
        showStatus('Помилка завантаження замовлень', 'error');
    }
}

function openCreateOrderModal() {
    newOrderItems = [];
    document.getElementById('newOrderCustomerId').value = '';
    document.getElementById('addItemId').value = '';
    document.getElementById('addItemQty').value = '1';
    renderOrderItems();
    document.getElementById('orderModal').style.display = 'block';
}

function closeOrderModal() {
    document.getElementById('orderModal').style.display = 'none';
}

function addOrderItem() {
    const pId = document.getElementById('addItemId').value;
    const qty = document.getElementById('addItemQty').value;

    if (!pId || !qty || qty <= 0) {
        alert("Введіть коректний ID товару та кількість");
        return;
    }

    newOrderItems.push({ product_id: parseInt(pId), quantity: parseInt(qty) });
    renderOrderItems();

    document.getElementById('addItemId').value = '';
    document.getElementById('addItemQty').value = '1';
    document.getElementById('addItemId').focus();
}

function renderOrderItems() {
    const container = document.getElementById('orderItemsList');
    if (newOrderItems.length === 0) {
        container.innerHTML = '<p style="color: #888; font-style: italic;">Кошик порожній</p>';
        return;
    }

    let html = '<ul style="padding-left: 20px; margin: 0;">';
    newOrderItems.forEach((item, index) => {
        html += `<li>Товар ID: <b>${item.product_id}</b> — ${item.quantity} шт.</li>`;
    });
    html += '</ul>';
    container.innerHTML = html;
}

async function submitNewOrder() {
    const custId = document.getElementById('newOrderCustomerId').value;

    if (!custId || newOrderItems.length === 0) {
        alert("Оберіть клієнта та додайте хоча б один товар");
        return;
    }

    try {
        const res = await fetch(`${API_URL}/orders`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                customerId: parseInt(custId),
                items: newOrderItems
            })
        });

        const data = await res.json();
        if (!res.ok) throw new Error(data.details || 'Помилка');

        showStatus(data.message, 'success');
        closeOrderModal();
        loadOrders();
    } catch (err) {
        alert("Помилка: " + err.message);
    }
}

async function loadMonthlyReport() {
    const y = document.getElementById('reportYear').value;
    const m = document.getElementById('reportMonth').value;

    if (!y || !m) return;

    try {
        const res = await fetch(`${API_URL}/analytics/monthly-report?year=${y}&month=${m}`);
        if (!res.ok) throw new Error('Помилка');
        const report = await res.json();

        const tbody = document.querySelector('#reportTable tbody');
        tbody.innerHTML = '';

        if (report.length === 0) {
            tbody.innerHTML = '<tr><td colspan="3" style="text-align:center">Даних немає</td></tr>';
            return;
        }

        let totalDays = 0;
        let totalRevenue = 0;

        report.forEach(r => {
            const row = `
                <tr>
                    <td>${extractDate(r.reportDate)}</td>
                    <td>${r.orderCount}</td>
                    <td>${r.dailyRevenue} грн.</td>
                </tr>`;
            tbody.innerHTML += row;

            totalDays += r.orderCount;
            totalRevenue += r.dailyRevenue;
        });

        const totalRow = `
            <tr style="font-weight:bold; border-top:2px solid #000;">
                <td>Усього</td>
                <td>${totalDays}</td>
                <td>${totalRevenue} грн.</td>
            </tr>`;

        tbody.innerHTML += totalRow;

    } catch (err) {
        showStatus('Помилка звіту', 'error');
    }
}

window.onclick = function (e) {
    if (e.target == document.getElementById('editModal')) closeEditModal();
    if (e.target == document.getElementById('orderModal')) closeOrderModal();
}

loadProducts();
loadCustomers();
loadOrders();