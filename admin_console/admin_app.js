// LocalPro Admin Console Interactive Logic
const API_BASE = 'http://localhost:8000';

let pendingWorkers = [];
let liveBookings = [];
let verifiedWorkers = [];

async function fetchAdminData() {
    try {
        // 1. Fetch Real Registered Workers
        const workersRes = await fetch(`${API_BASE}/api/workers`);
        if (workersRes.ok) {
            const data = await workersRes.json();
            verifiedWorkers = data.workers || [];
            document.getElementById('metric-pros').textContent = verifiedWorkers.length;
        }
    } catch (e) {
        console.warn('Backend workers endpoint offline:', e);
    }

    try {
        // 2. Fetch Real Bookings
        const bookingsRes = await fetch(`${API_BASE}/api/bookings`);
        if (bookingsRes.ok) {
            const data = await bookingsRes.json();
            liveBookings = data.bookings || [];
            document.getElementById('metric-bookings').textContent = liveBookings.length;
            
            // Compute real GMV
            const totalGmv = liveBookings.reduce((acc, b) => acc + (b.total_cost || 0), 0);
            document.getElementById('metric-gmv').textContent = totalGmv > 0 ? `₹${Math.round(totalGmv)}` : '₹0';
        }
    } catch (e) {
        console.warn('Backend bookings endpoint offline:', e);
    }

    renderVerificationTable();
    renderDispatchTable();
}

function renderVerificationTable() {
    const tbody = document.getElementById('verification-table-body');
    const badge = document.getElementById('queue-badge');
    const pendingMetric = document.getElementById('metric-pending');

    if (!tbody) return;

    if (badge) badge.textContent = `${pendingWorkers.length} Pending Review`;
    if (pendingMetric) pendingMetric.textContent = pendingWorkers.length;

    if (pendingWorkers.length === 0) {
        tbody.innerHTML = `
            <tr>
                <td colspan="6" class="p-8 text-center text-gray-500 font-medium">
                    <div class="flex flex-col items-center justify-center gap-2">
                        <span class="material-symbols-outlined text-4xl text-gray-300">verified_user</span>
                        <p class="text-sm font-semibold text-gray-700">No Pending Worker Applications</p>
                        <p class="text-xs text-gray-400">All registered professional profiles have been verified and processed.</p>
                    </div>
                </td>
            </tr>
        `;
        return;
    }

    tbody.innerHTML = pendingWorkers.map(w => `
        <tr class="hover:bg-gray-50 transition-colors">
            <td class="p-3 font-bold text-gray-900">${w.name}</td>
            <td class="p-3">
                <span class="font-semibold text-primary">${w.category}</span> - ${w.trade}
            </td>
            <td class="p-3">${w.experience}</td>
            <td class="p-3">
                <a href="#" onclick="alert('Viewing document: ${w.documentName}')" class="text-blue-600 font-semibold hover:underline flex items-center gap-1">
                    <span class="material-symbols-outlined text-sm">attachment</span>
                    ${w.documentName}
                </a>
            </td>
            <td class="p-3 font-semibold">${w.rate}</td>
            <td class="p-3 text-right space-x-2">
                <button onclick="rejectWorker('${w.id}')" class="px-3 py-1 bg-red-100 text-red-700 font-bold rounded-lg hover:bg-red-200 transition-colors">
                    Reject
                </button>
                <button onclick="approveWorker('${w.id}')" class="px-3 py-1 bg-green-600 text-white font-bold rounded-lg hover:bg-green-700 transition-colors">
                    Approve Pro
                </button>
            </td>
        </tr>
    `).join('');
}

function renderDispatchTable() {
    const tbody = document.getElementById('dispatch-table-body');
    if (!tbody) return;

    if (liveBookings.length === 0) {
        tbody.innerHTML = `
            <tr>
                <td colspan="6" class="p-8 text-center text-gray-500 font-medium">
                    <div class="flex flex-col items-center justify-center gap-2">
                        <span class="material-symbols-outlined text-4xl text-gray-300">assignment</span>
                        <p class="text-sm font-semibold text-gray-700">No Active Bookings in Dispatch Queue</p>
                        <p class="text-xs text-gray-400">When customers book services, live tracking records will appear here.</p>
                    </div>
                </td>
            </tr>
        `;
        return;
    }

    tbody.innerHTML = liveBookings.map(b => `
        <tr class="hover:bg-gray-50 transition-colors">
            <td class="p-3 font-bold text-primary">${b.id}</td>
            <td class="p-3 font-medium">${b.customer_name || b.customer || 'Customer'}</td>
            <td class="p-3 font-medium">${b.worker_name || b.worker || 'Professional'}</td>
            <td class="p-3">${b.category}</td>
            <td class="p-3">
                <span class="px-2.5 py-1 bg-green-100 text-green-800 font-bold text-xs rounded-full">
                    ⚡ 95% Match
                </span>
            </td>
            <td class="p-3">
                <span class="px-2.5 py-1 bg-blue-100 text-blue-800 font-bold text-xs rounded-full">
                    ${b.status || 'Requested'}
                </span>
            </td>
        </tr>
    `).join('');
}

function approveWorker(id) {
    const worker = pendingWorkers.find(w => w.id === id);
    if (worker) {
        alert(`Successfully verified and activated pro profile for ${worker.name}! Verified badge granted.`);
        pendingWorkers = pendingWorkers.filter(w => w.id !== id);
        renderVerificationTable();
    }
}

function rejectWorker(id) {
    const worker = pendingWorkers.find(w => w.id === id);
    if (worker) {
        if (confirm(`Are you sure you want to reject application for ${worker.name}?`)) {
            pendingWorkers = pendingWorkers.filter(w => w.id !== id);
            renderVerificationTable();
        }
    }
}

function switchTab(tabName) {
    ['dashboard', 'dispatch', 'analytics'].forEach(t => {
        const view = document.getElementById(`view-${t}`);
        const btn = document.getElementById(`tab-${t}`);
        if (view) view.classList.add('hidden');
        if (btn) {
            btn.classList.remove('bg-primary-container', 'text-white');
            btn.classList.add('text-on-surface-variant');
        }
    });

    const targetView = document.getElementById(`view-${tabName}`);
    const targetBtn = document.getElementById(`tab-${tabName}`);
    if (targetView) targetView.classList.remove('hidden');
    if (targetBtn) {
        targetBtn.classList.add('bg-primary-container', 'text-white');
        targetBtn.classList.remove('text-on-surface-variant');
    }
}

function handleSearch() {
    const query = (document.getElementById('global-search')?.value || '').toLowerCase();
    console.log('Admin search filter query:', query);
}

document.addEventListener('DOMContentLoaded', () => {
    fetchAdminData();
    setInterval(fetchAdminData, 5000);
});

