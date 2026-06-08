// js/dashboard.js

let currentUser = null;
const tableCache = {};

// Dynamic table name resolver (English vs Turkish fallback)
async function resolveTable(preferred, fallback, testCol = 'id') {
    const cacheKey = preferred + '_' + testCol;
    if (tableCache[cacheKey]) return tableCache[cacheKey];
    try {
        const { error } = await supabase.from(preferred).select(testCol).limit(1);
        if (error && error.code === '42P01') { // Relation does not exist
            tableCache[cacheKey] = fallback;
            return fallback;
        }
        tableCache[cacheKey] = preferred;
        return preferred;
    } catch (err) {
        tableCache[cacheKey] = fallback;
        return fallback;
    }
}

document.addEventListener('DOMContentLoaded', async () => {
    const sessionStr = localStorage.getItem('gk_admin_session');
    if (!sessionStr) return; // auth.js will redirect
    
    currentUser = JSON.parse(sessionStr);
    
    // Update UI with user info
    document.getElementById('userNameDisplay').textContent = currentUser.full_name;
    document.getElementById('userRoleDisplay').textContent = currentUser.role;
    if (currentUser.avatar_path) {
        document.getElementById('userAvatarDisplay').style.backgroundImage = `url(${currentUser.avatar_path})`;
        document.getElementById('userAvatarDisplay').textContent = '';
    }
    
    // Role based sidebar visibility
    const role = currentUser.role;
    const navUsers = document.getElementById('navUsers');
    const navMenu = document.getElementById('navMenu');
    const navCalendar = document.getElementById('navCalendar');
    
    // Setup Navigation Tabs
    const navItems = document.querySelectorAll('.nav-item');
    const tabContents = document.querySelectorAll('.tab-content');
    
    if (role === 'Öğretim Görevlisi') {
        if (navUsers) navUsers.style.display = 'none';
        if (navMenu) navMenu.style.display = 'none';
        if (navCalendar) navCalendar.style.display = 'none';
        
        // Force reset active tab to dashboardTab (Genel Özet) on login/load
        navItems.forEach(nav => {
            if (nav.getAttribute('data-target') === 'dashboardTab') {
                nav.classList.add('active');
            } else {
                nav.classList.remove('active');
            }
        });
        tabContents.forEach(tab => {
            if (tab.id === 'dashboardTab') {
                tab.classList.add('active');
            } else {
                tab.classList.remove('active');
            }
        });
    } else {
        if (navUsers) navUsers.style.display = 'flex';
        if (navMenu) navMenu.style.display = 'flex';
        if (navCalendar) navCalendar.style.display = 'flex';
    }
    
    navItems.forEach(item => {
        item.addEventListener('click', async (e) => {
            if (item.id === 'logoutBtn') return;
            e.preventDefault();
            
            navItems.forEach(nav => nav.classList.remove('active'));
            tabContents.forEach(tab => tab.classList.remove('active'));
            
            item.classList.add('active');
            const targetId = item.getAttribute('data-target');
            document.getElementById(targetId).classList.add('active');
            
            // Trigger load data for selected tab
            await loadTabData(targetId);
        });
    });

    // Populate Courses in selects when loading dropdowns
    setupSelectListeners();

    // Role change listeners to toggle student-specific fields
    const newRoleSelect = document.getElementById('newRole');
    if (newRoleSelect) {
        newRoleSelect.addEventListener('change', () => toggleStudentFields('newRole', 'newStudentFields'));
        toggleStudentFields('newRole', 'newStudentFields');
    }
    
    const editRoleSelect = document.getElementById('editRole');
    if (editRoleSelect) {
        editRoleSelect.addEventListener('change', () => toggleStudentFields('editRole', 'editStudentFields'));
    }

    // Initial Load - Dashboard Tab
    await loadTabData('dashboardTab');
});

// Load data depending on selected tab
async function loadTabData(tabId) {
    try {
        switch(tabId) {
            case 'dashboardTab':
                await loadDashboardStats();
                break;
            case 'usersTab':
                await loadUsers();
                break;
            case 'coursesTab':
                await loadCourses();
                break;
            case 'announcementsTab':
                await loadAnnouncements();
                break;
            case 'assignmentsTab':
                await loadAssignments();
                break;
            case 'menuTab':
                await loadMenu();
                break;
            case 'calendarTab':
                await loadCalendar();
                break;
        }
    } catch (err) {
        console.error(`Tab ${tabId} loading error:`, err);
    }
}

// ==========================================
// 1. DASHBOARD STATS
// ==========================================
async function loadDashboardStats() {
    try {
        const pTable = await resolveTable('profiles', 'profiller');
        const cTable = await resolveTable('courses', 'dersler');
        const aTable = await resolveTable('announcements', 'duyurular');
        const asTable = await resolveTable('assignments', 'odevler');

        // Total Students
        const studentsRes = await supabase.from(pTable).select('*', { count: 'exact', head: true }).eq('role', 'Öğrenci');
        document.getElementById('statStudentsCount').textContent = studentsRes.count || 0;

        // Total Courses
        const coursesRes = await supabase.from(cTable).select('*', { count: 'exact', head: true });
        document.getElementById('statCoursesCount').textContent = coursesRes.count || 0;

        // Active Announcements (scope matches, or total)
        const annRes = await supabase.from(aTable).select('*', { count: 'exact', head: true });
        document.getElementById('statAnnouncementsCount').textContent = annRes.count || 0;

        // Pending Assignments (is_completed is false)
        const assignRes = await supabase.from(asTable).select('*', { count: 'exact', head: true }).eq('is_completed', false);
        document.getElementById('statAssignmentsCount').textContent = assignRes.count || 0;

    } catch (err) {
        console.error('Stats loading error:', err);
    }
}

// ==========================================
// 2. USER MANAGEMENT
// ==========================================
let usersList = [];
async function loadUsers() {
    const tbody = document.getElementById('usersTableBody');
    tbody.innerHTML = '<tr><td colspan="6">Yükleniyor...</td></tr>';
    
    try {
        const pTable = await resolveTable('profiles', 'profiller');
        const { data, error } = await supabase.from(pTable).select('*').order('full_name');
        if (error) throw error;
        
        usersList = data;
        renderUsers(usersList);
    } catch (err) {
        console.error('Load users error:', err);
        tbody.innerHTML = '<tr><td colspan="6">Veriler yüklenirken hata oluştu.</td></tr>';
    }
}

function renderUsers(users) {
    const tbody = document.getElementById('usersTableBody');
    tbody.innerHTML = '';
    
    const searchVal = document.getElementById('userSearchInput').value.toLowerCase();
    const roleVal = document.getElementById('userRoleFilter').value;
    
    const filtered = users.filter(u => {
        const matchesSearch = u.full_name.toLowerCase().includes(searchVal) || 
                              (u.student_number && u.student_number.toLowerCase().includes(searchVal));
        const matchesRole = roleVal === '' || u.role === roleVal;
        return matchesSearch && matchesRole;
    });

    if (filtered.length === 0) {
        tbody.innerHTML = '<tr><td colspan="6">Kullanıcı bulunamadı.</td></tr>';
        return;
    }

    filtered.forEach(u => {
        const tr = document.createElement('tr');
        let badgeClass = 'badge-student';
        if (u.role === 'Admin' || u.role === 'İdare') badgeClass = 'badge-admin';
        else if (u.role.includes('Öğretim') || u.role.includes('Öğretmen')) badgeClass = 'badge-teacher';

        tr.innerHTML = `
            <td>
                <div style="display:flex; align-items:center; gap:8px;">
                    <div class="avatar" style="width:30px; height:30px; font-size:12px; background-image: ${u.avatar_path ? `url(${u.avatar_path})` : 'none'}">${u.avatar_path ? '' : u.full_name[0]}</div>
                    <span>${u.full_name}</span>
                </div>
            </td>
            <td>${u.student_number || '-'}</td>
            <td><span class="badge ${badgeClass}">${u.role}</span></td>
            <td>${u.department || '-'}</td>
            <td>${u.gpa !== undefined && u.gpa !== null ? u.gpa : '-'}</td>
            <td>
                <button class="action-btn edit" onclick="openEditUserModal('${u.id}')">Düzenle</button>
                <button class="action-btn delete" onclick="deleteUser('${u.id}')">Sil</button>
            </td>
        `;
        tbody.appendChild(tr);
    });
}

document.getElementById('userSearchInput').addEventListener('input', () => renderUsers(usersList));
document.getElementById('userRoleFilter').addEventListener('change', () => renderUsers(usersList));

// Add User
document.getElementById('addUserForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    btn.textContent = 'Kaydediliyor...';

    try {
        const email = document.getElementById('newEmail').value;
        const password = document.getElementById('newPassword').value;
        
        // 1. Create in auth.users
        const { data: authData, error: authError } = await supabase.auth.signUp({
            email: email,
            password: password
        });

        if (authError) throw authError;
        if (!authData.user) throw new Error('Kullanıcı auth kaydı oluşturulamadı.');

        const authUserId = authData.user.id;
        
        // 2. Insert into profiles
        const pTable = await resolveTable('profiles', 'profiller');
        const newProfile = {
            id: authUserId,
            full_name: document.getElementById('newName').value,
            student_number: document.getElementById('newNumber').value,
            department: document.getElementById('newDept').value,
            grade: document.getElementById('newGrade').value,
            gpa: document.getElementById('newGpa').value || '0.00',
            bio: document.getElementById('newBio').value,
            role: document.getElementById('newRole').value,
            notifications_enabled: document.getElementById('newNotifEnabled').checked,
            avatar_path: document.getElementById('newAvatarPath').value || null
        };

        const { error: profileError } = await supabase.from(pTable).upsert(newProfile);
        if (profileError) throw profileError;

        alert('Kullanıcı başarıyla oluşturuldu ve profile tablosuna kaydedildi!');
        closeModal('addUserModal');
        e.target.reset();
        toggleStudentFields('newRole', 'newStudentFields');
        await loadUsers();
    } catch (err) {
        console.error(err);
        let errorMsg = err.message || err;
        if (typeof errorMsg === 'string') {
            if (errorMsg.toLowerCase().includes('email rate limit exceeded')) {
                errorMsg = "Supabase e-posta gönderme limitine ulaşıldı (Email Rate Limit Exceeded).\n\n" +
                           "Çözüm: Bu hatayı tamamen çözmek için Supabase Dashboard (https://supabase.com) panelinize gidin:\n" +
                           "1. Sol menüden 'Authentication' sekmesine tıklayın.\n" +
                           "2. 'Settings' -> 'Providers' -> 'Email' ayarlarını açın.\n" +
                           "3. 'Confirm email' (E-posta doğrulaması) seçeneğini KAPATIN (Disable) ve kaydedin.\n\n" +
                           "Böylece Supabase aktivasyon e-postası göndermeye çalışmayacak ve limitsiz bir şekilde anında kullanıcı oluşturabileceksiniz.";
            } else if (errorMsg.toLowerCase().includes('email signups are disabled')) {
                errorMsg = "E-posta ile kayıt olma özelliği kapalı (Email signups are disabled).\n\n" +
                           "Çözüm: Supabase Dashboard (https://supabase.com) panelinize gidin:\n" +
                           "1. Sol menüden 'Authentication' sekmesine tıklayın.\n" +
                           "2. 'Settings' -> 'Providers' -> 'Email' ayarlarını açın.\n" +
                           "3. 'Enable Email Signup' (E-posta ile kaydı etkinleştir) seçeneğinin AÇIK (Enable) olduğundan emin olun.\n" +
                           "4. Ancak hemen altındaki 'Confirm email' (E-posta doğrulaması) seçeneğini KAPATIN (Disable) ve kaydedin.";
            }
        }
        alert('Kullanıcı eklenirken hata:\n\n' + errorMsg);
    } finally {
        btn.disabled = false;
        btn.textContent = 'Kullanıcıyı Kaydet';
    }
});

// Edit User Modal Open
async function openEditUserModal(id) {
    const u = usersList.find(user => user.id === id);
    if (!u) return;

    document.getElementById('editUserId').value = u.id;
    document.getElementById('editName').value = u.full_name;
    document.getElementById('editNumber').value = u.student_number || '';
    document.getElementById('editRole').value = u.role;

    // Toggle fields and populate select options first
    toggleStudentFields('editRole', 'editStudentFields');

    document.getElementById('editDept').value = u.department || 'Bilgisayar Mühendisliği';
    document.getElementById('editGrade').value = u.grade || '1. Sınıf';
    document.getElementById('editGpa').value = u.gpa || '0.00';
    document.getElementById('editAvatarPath').value = u.avatar_path || '';
    document.getElementById('editBio').value = u.bio || '';
    document.getElementById('editNotifEnabled').checked = u.notifications_enabled || false;

    openModal('editUserModal');
}

// Edit User Submit
document.getElementById('editUserForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    btn.textContent = 'Kaydediliyor...';

    try {
        const id = document.getElementById('editUserId').value;
        const pTable = await resolveTable('profiles', 'profiller');
        
        const updatedProfile = {
            full_name: document.getElementById('editName').value,
            role: document.getElementById('editRole').value,
            department: document.getElementById('editDept').value,
            grade: document.getElementById('editGrade').value,
            gpa: document.getElementById('editGpa').value || '0.00',
            avatar_path: document.getElementById('editAvatarPath').value || null,
            bio: document.getElementById('editBio').value,
            notifications_enabled: document.getElementById('editNotifEnabled').checked
        };

        const { error } = await supabase.from(pTable).update(updatedProfile).eq('id', id);
        if (error) throw error;

        alert('Kullanıcı güncellendi.');
        closeModal('editUserModal');
        await loadUsers();
    } catch (err) {
        console.error(err);
        alert('Kullanıcı güncellenirken hata.');
    } finally {
        btn.disabled = false;
        btn.textContent = 'Güncellemeleri Kaydet';
    }
});

// Delete User
async function deleteUser(id) {
    if (!confirm('Bu kullanıcıyı silmek istediğinize emin misiniz? (Not: Yalnızca profiles tablosundaki kayıt silinecektir)')) return;
    try {
        const pTable = await resolveTable('profiles', 'profiller');
        const { error } = await supabase.from(pTable).delete().eq('id', id);
        if (error) throw error;
        alert('Kullanıcı profil kaydı silindi.');
        await loadUsers();
    } catch (err) {
        console.error(err);
        alert('Kullanıcı silinirken hata oluştu.');
    }
}

// ==========================================
// 3. COURSE MANAGEMENT
// ==========================================
let coursesList = [];
async function loadCourses() {
    const tbody = document.getElementById('coursesTableBody');
    tbody.innerHTML = '<tr><td colspan="6">Yükleniyor...</td></tr>';
    try {
        const cTable = await resolveTable('courses', 'dersler');
        const { data, error } = await supabase.from(cTable).select('*').order('title');
        if (error) throw error;
        
        coursesList = data;
        tbody.innerHTML = '';
        coursesList.forEach(c => {
            const tr = document.createElement('tr');
            tr.innerHTML = `
                <td>${c.code || '-'}</td>
                <td>${c.title}</td>
                <td>${c.instructor || '-'}</td>
                <td>${c.credit || '-'}</td>
                <td>${c.ects || '-'}</td>
                <td>
                    <button class="action-btn edit" onclick="openEditCourseModal('${c.id}')">Düzenle</button>
                    <button class="action-btn delete" onclick="deleteCourse('${c.id}')">Sil</button>
                </td>
            `;
            tbody.appendChild(tr);
        });
    } catch (err) {
        console.error(err);
        tbody.innerHTML = '<tr><td colspan="6">Hata oluştu.</td></tr>';
    }
}

document.getElementById('addCourseForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const cTable = await resolveTable('courses', 'dersler');
        const course = {
            code: document.getElementById('courseCode').value,
            title: document.getElementById('courseTitle').value,
            instructor: document.getElementById('courseInstructor').value,
            credit: document.getElementById('courseCredit').value,
            ects: document.getElementById('courseEcts').value
        };
        const { error } = await supabase.from(cTable).insert(course);
        if (error) throw error;
        alert('Ders eklendi.');
        closeModal('addCourseModal');
        e.target.reset();
        await loadCourses();
    } catch (err) {
        console.error(err);
        alert('Ders eklenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function openEditCourseModal(id) {
    const c = coursesList.find(course => course.id === id);
    if (!c) return;
    document.getElementById('editCourseId').value = c.id;
    document.getElementById('editCourseCode').value = c.code || '';
    document.getElementById('editCourseTitle').value = c.title;
    document.getElementById('editCourseInstructor').value = c.instructor || '';
    document.getElementById('editCourseCredit').value = c.credit || '';
    document.getElementById('editCourseEcts').value = c.ects || '';
    openModal('editCourseModal');
}

document.getElementById('editCourseForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const id = document.getElementById('editCourseId').value;
        const cTable = await resolveTable('courses', 'dersler');
        const updatedCourse = {
            code: document.getElementById('editCourseCode').value,
            title: document.getElementById('editCourseTitle').value,
            instructor: document.getElementById('editCourseInstructor').value,
            credit: document.getElementById('editCourseCredit').value,
            ects: document.getElementById('editCourseEcts').value
        };
        const { error } = await supabase.from(cTable).update(updatedCourse).eq('id', id);
        if (error) throw error;
        alert('Ders güncellendi.');
        closeModal('editCourseModal');
        await loadCourses();
    } catch (err) {
        console.error(err);
        alert('Ders güncellenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function deleteCourse(id) {
    if (!confirm('Dersi silmek istediğinizden emin misiniz?')) return;
    try {
        const cTable = await resolveTable('courses', 'dersler');
        const { error } = await supabase.from(cTable).delete().eq('id', id);
        if (error) throw error;
        alert('Ders silindi.');
        await loadCourses();
    } catch (err) {
        console.error(err);
        alert('Ders silinirken hata oluştu.');
    }
}

// ==========================================
// 4. ANNOUNCEMENTS
// ==========================================
let announcementsList = [];
async function loadAnnouncements() {
    const tbody = document.getElementById('announcementsTableBody');
    tbody.innerHTML = '<tr><td colspan="6">Yükleniyor...</td></tr>';
    try {
        const aTable = await resolveTable('announcements', 'duyurular');
        const { data, error } = await supabase.from(aTable).select('*').order('published_at', { ascending: false });
        if (error) throw error;
        
        announcementsList = data;
        renderAnnouncements();
    } catch (err) {
        console.error(err);
        tbody.innerHTML = '<tr><td colspan="6">Hata oluştu.</td></tr>';
    }
}

function renderAnnouncements() {
    const tbody = document.getElementById('announcementsTableBody');
    tbody.innerHTML = '';
    const filterScope = document.getElementById('annScopeFilter').value;
    
    const filtered = announcementsList.filter(a => {
        return filterScope === '' || a.scope === filterScope;
    });

    if (filtered.length === 0) {
        tbody.innerHTML = '<tr><td colspan="6">Duyuru bulunamadı.</td></tr>';
        return;
    }

    filtered.forEach(a => {
        const dateStr = a.published_at ? new Date(a.published_at).toLocaleString('tr-TR') : '-';
        const tr = document.createElement('tr');
        tr.innerHTML = `
            <td>${a.title}</td>
            <td><span class="badge badge-student">${a.scope}</span></td>
            <td>${a.course_id || '-'}</td>
            <td>${a.description || '-'}</td>
            <td>${dateStr}</td>
            <td>
                <button class="action-btn edit" onclick="openEditAnnouncementModal('${a.id}')">Düzenle</button>
                <button class="action-btn delete" onclick="deleteAnnouncement('${a.id}')">Sil</button>
            </td>
        `;
        tbody.appendChild(tr);
    });
}

document.getElementById('annScopeFilter').addEventListener('change', renderAnnouncements);

document.getElementById('addAnnouncementForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const aTable = await resolveTable('announcements', 'duyurular');
        const scope = document.getElementById('annScope').value;
        const newAnn = {
            title: document.getElementById('annTitle').value,
            description: document.getElementById('annDesc').value,
            scope: scope,
            course_id: scope === 'ders' ? document.getElementById('annCourseId').value : null,
            published_at: new Date().toISOString(),
            is_new: true
        };
        const { error } = await supabase.from(aTable).insert(newAnn);
        if (error) throw error;
        alert('Duyuru yayınlandı (Realtime olarak tüm mobil cihazlarda görünecektir).');
        closeModal('addAnnouncementModal');
        e.target.reset();
        await loadAnnouncements();
    } catch (err) {
        console.error(err);
        alert('Duyuru eklenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function openEditAnnouncementModal(id) {
    const a = announcementsList.find(ann => ann.id === id);
    if (!a) return;
    
    document.getElementById('editAnnId').value = a.id;
    document.getElementById('editAnnTitle').value = a.title;
    document.getElementById('editAnnScope').value = a.scope;
    document.getElementById('editAnnDesc').value = a.description || '';
    
    const courseGroup = document.getElementById('editAnnCourseSelectGroup');
    if (a.scope === 'ders') {
        courseGroup.style.display = 'block';
        document.getElementById('editAnnCourseId').value = a.course_id || '';
    } else {
        courseGroup.style.display = 'none';
    }
    
    openModal('editAnnouncementModal');
}

document.getElementById('editAnnouncementForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const id = document.getElementById('editAnnId').value;
        const aTable = await resolveTable('announcements', 'duyurular');
        const scope = document.getElementById('editAnnScope').value;
        
        const updated = {
            title: document.getElementById('editAnnTitle').value,
            description: document.getElementById('editAnnDesc').value,
            scope: scope,
            course_id: scope === 'ders' ? document.getElementById('editAnnCourseId').value : null
        };
        
        const { error } = await supabase.from(aTable).update(updated).eq('id', id);
        if (error) throw error;
        alert('Duyuru güncellendi.');
        closeModal('editAnnouncementModal');
        await loadAnnouncements();
    } catch (err) {
        console.error(err);
        alert('Duyuru güncellenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function deleteAnnouncement(id) {
    if (!confirm('Duyuruyu silmek istediğinizden emin misiniz?')) return;
    try {
        const aTable = await resolveTable('announcements', 'duyurular');
        const { error } = await supabase.from(aTable).delete().eq('id', id);
        if (error) throw error;
        alert('Duyuru silindi.');
        await loadAnnouncements();
    } catch (err) {
        console.error(err);
        alert('Duyuru silinirken hata oluştu.');
    }
}

// Toggle Course select depending on scope
document.getElementById('annScope').addEventListener('change', (e) => {
    const courseGroup = document.getElementById('annCourseSelectGroup');
    if (e.target.value === 'ders') {
        courseGroup.style.display = 'block';
    } else {
        courseGroup.style.display = 'none';
    }
});
document.getElementById('editAnnScope').addEventListener('change', (e) => {
    const courseGroup = document.getElementById('editAnnCourseSelectGroup');
    if (e.target.value === 'ders') {
        courseGroup.style.display = 'block';
    } else {
        courseGroup.style.display = 'none';
    }
});

// ==========================================
// 5. ASSIGNMENTS
// ==========================================
let assignmentsList = [];
async function loadAssignments() {
    const tbody = document.getElementById('assignmentsTableBody');
    tbody.innerHTML = '<tr><td colspan="7">Yükleniyor...</td></tr>';
    try {
        const asTable = await resolveTable('assignments', 'odevler');
        const { data, error } = await supabase.from(asTable).select('*').order('deadline', { ascending: true });
        if (error) throw error;
        
        assignmentsList = data;
        tbody.innerHTML = '';
        
        // Fetch profiles & courses to display names
        const pTable = await resolveTable('profiles', 'profiller');
        const cTable = await resolveTable('courses', 'dersler');
        const { data: profs } = await supabase.from(pTable).select('id, full_name');
        const { data: crs } = await supabase.from(cTable).select('id, title');
        
        const profMap = {};
        if (profs) profs.forEach(p => profMap[p.id] = p.full_name);
        const crsMap = {};
        if (crs) crs.forEach(c => crsMap[c.id] = c.title);

        assignmentsList.forEach(a => {
            const tr = document.createElement('tr');
            const dateStr = a.deadline ? new Date(a.deadline).toLocaleString('tr-TR') : '-';
            const badgeClass = a.is_completed ? 'badge-success' : (a.status === 'Gecikmiş' ? 'badge-admin' : 'badge-teacher');
            
            tr.innerHTML = `
                <td>${a.title}</td>
                <td>${profMap[a.profile_id] || a.profile_id}</td>
                <td>${crsMap[a.course_id] || a.course_id}</td>
                <td>${dateStr}</td>
                <td><span class="badge ${badgeClass}">${a.status || 'Aktif'}</span></td>
                <td>${a.is_completed ? 'Evet' : 'Hayır'}</td>
                <td>
                    <button class="action-btn edit" onclick="openEditAssignmentModal('${a.id}')">Düzenle</button>
                    <button class="action-btn delete" onclick="deleteAssignment('${a.id}')">Sil</button>
                </td>
            `;
            tbody.appendChild(tr);
        });
    } catch (err) {
        console.error(err);
        tbody.innerHTML = '<tr><td colspan="7">Hata oluştu.</td></tr>';
    }
}

document.getElementById('addAssignmentForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const asTable = await resolveTable('assignments', 'odevler');
        const deadline = document.getElementById('assignDeadline').value;
        const newAssign = {
            title: document.getElementById('assignTitle').value,
            profile_id: document.getElementById('assignProfileId').value,
            course_id: document.getElementById('assignCourseId').value,
            deadline: new Date(deadline).toISOString(),
            description: document.getElementById('assignDesc').value,
            status: document.getElementById('assignStatus').value,
            is_completed: document.getElementById('assignIsCompleted').checked
        };
        const { error } = await supabase.from(asTable).insert(newAssign);
        if (error) throw error;
        alert('Ödev atandı.');
        closeModal('addAssignmentModal');
        e.target.reset();
        await loadAssignments();
    } catch (err) {
        console.error(err);
        alert('Ödev eklenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function openEditAssignmentModal(id) {
    const a = assignmentsList.find(as => as.id === id);
    if (!a) return;
    
    document.getElementById('editAssignId').value = a.id;
    document.getElementById('editAssignTitle').value = a.title;
    document.getElementById('editAssignProfileId').value = a.profile_id;
    document.getElementById('editAssignCourseId').value = a.course_id;
    
    if (a.deadline) {
        const date = new Date(a.deadline);
        date.setMinutes(date.getMinutes() - date.getTimezoneOffset());
        document.getElementById('editAssignDeadline').value = date.toISOString().slice(0, 16);
    }
    
    document.getElementById('editAssignDesc').value = a.description || '';
    document.getElementById('editAssignStatus').value = a.status || 'Aktif';
    document.getElementById('editAssignIsCompleted').checked = a.is_completed || false;
    
    openModal('editAssignmentModal');
}

document.getElementById('editAssignmentForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const id = document.getElementById('editAssignId').value;
        const asTable = await resolveTable('assignments', 'odevler');
        const deadline = document.getElementById('editAssignDeadline').value;
        
        const updated = {
            title: document.getElementById('editAssignTitle').value,
            profile_id: document.getElementById('editAssignProfileId').value,
            course_id: document.getElementById('editAssignCourseId').value,
            deadline: new Date(deadline).toISOString(),
            description: document.getElementById('editAssignDesc').value,
            status: document.getElementById('editAssignStatus').value,
            is_completed: document.getElementById('editAssignIsCompleted').checked
        };
        
        const { error } = await supabase.from(asTable).update(updated).eq('id', id);
        if (error) throw error;
        alert('Ödev güncellendi.');
        closeModal('editAssignmentModal');
        await loadAssignments();
    } catch (err) {
        console.error(err);
        alert('Ödev güncellenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function deleteAssignment(id) {
    if (!confirm('Ödevi silmek istediğinizden emin misiniz?')) return;
    try {
        const asTable = await resolveTable('assignments', 'odevler');
        const { error } = await supabase.from(asTable).delete().eq('id', id);
        if (error) throw error;
        alert('Ödev silindi.');
        await loadAssignments();
    } catch (err) {
        console.error(err);
        alert('Ödev silinirken hata.');
    }
}

// ==========================================
// 6. MENU (YEMEK MENÜSÜ)
// ==========================================
let menuList = [];
async function loadMenu() {
    const tbody = document.getElementById('menuTableBody');
    tbody.innerHTML = '<tr><td colspan="3">Yükleniyor...</td></tr>';
    try {
        const mTable = await resolveTable('menu_items', 'menu_ogeleri');
        const { data, error } = await supabase.from(mTable).select('*').order('menu_date', { ascending: false });
        if (error) throw error;
        
        menuList = data;
        tbody.innerHTML = '';
        menuList.forEach(m => {
            const tr = document.createElement('tr');
            tr.innerHTML = `
                <td>${m.menu_date}</td>
                <td>${m.title}</td>
                <td>
                    <button class="action-btn edit" onclick="openEditMenuModal('${m.id}')">Düzenle</button>
                    <button class="action-btn delete" onclick="deleteMenu('${m.id}')">Sil</button>
                </td>
            `;
            tbody.appendChild(tr);
        });
    } catch (err) {
        console.error(err);
        tbody.innerHTML = '<tr><td colspan="3">Hata.</td></tr>';
    }
}

document.getElementById('addMenuForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const mTable = await resolveTable('menu_items', 'menu_ogeleri');
        const item = {
            menu_date: document.getElementById('menuDate').value,
            title: document.getElementById('menuTitle').value
        };
        const { error } = await supabase.from(mTable).insert(item);
        if (error) throw error;
        alert('Yemek menüsü eklendi.');
        closeModal('addMenuModal');
        e.target.reset();
        await loadMenu();
    } catch (err) {
        console.error(err);
        alert('Yemek menüsü eklenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function openEditMenuModal(id) {
    const m = menuList.find(menu => menu.id === id);
    if (!m) return;
    document.getElementById('editMenuId').value = m.id;
    document.getElementById('editMenuDate').value = m.menu_date;
    document.getElementById('editMenuTitle').value = m.title;
    openModal('editMenuModal');
}

document.getElementById('editMenuForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const id = document.getElementById('editMenuId').value;
        const mTable = await resolveTable('menu_items', 'menu_ogeleri');
        const updated = {
            menu_date: document.getElementById('editMenuDate').value,
            title: document.getElementById('editMenuTitle').value
        };
        const { error } = await supabase.from(mTable).update(updated).eq('id', id);
        if (error) throw error;
        alert('Yemek menüsü güncellendi.');
        closeModal('editMenuModal');
        await loadMenu();
    } catch (err) {
        console.error(err);
        alert('Yemek menüsü güncellenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function deleteMenu(id) {
    if (!confirm('Yemek menüsünü silmek istiyor musunuz?')) return;
    try {
        const mTable = await resolveTable('menu_items', 'menu_ogeleri');
        const { error } = await supabase.from(mTable).delete().eq('id', id);
        if (error) throw error;
        alert('Yemek menüsü silindi.');
        await loadMenu();
    } catch (err) {
        console.error(err);
        alert('Yemek menüsü silinirken hata.');
    }
}

// ==========================================
// 7. CALENDAR (AKADEMİK TAKVİM)
// ==========================================
let calendarList = [];
async function loadCalendar() {
    const tbody = document.getElementById('calendarTableBody');
    tbody.innerHTML = '<tr><td colspan="4">Yükleniyor...</td></tr>';
    try {
        const calTable = await resolveTable('calendar_events', 'akademik_takvim');
        const { data, error } = await supabase.from(calTable).select('*');
        if (error) throw error;
        
        calendarList = data;
        tbody.innerHTML = '';
        calendarList.forEach(c => {
            const tr = document.createElement('tr');
            tr.innerHTML = `
                <td>${c.title}</td>
                <td>${c.range_label}</td>
                <td>
                    <div style="display:flex; align-items:center; gap:8px;">
                        <span style="display:inline-block; width:16px; height:16px; border-radius:4px; background:${c.color || '#fff'}"></span>
                        <code>${c.color || '-'}</code>
                    </div>
                </td>
                <td>
                    <button class="action-btn edit" onclick="openEditCalendarModal('${c.id}')">Düzenle</button>
                    <button class="action-btn delete" onclick="deleteCalendar('${c.id}')">Sil</button>
                </td>
            `;
            tbody.appendChild(tr);
        });
    } catch (err) {
        console.error(err);
        tbody.innerHTML = '<tr><td colspan="4">Hata.</td></tr>';
    }
}

document.getElementById('addCalendarForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const calTable = await resolveTable('calendar_events', 'akademik_takvim');
        const item = {
            title: document.getElementById('calTitle').value,
            range_label: document.getElementById('calRange').value,
            color: document.getElementById('calColor').value
        };
        const { error } = await supabase.from(calTable).insert(item);
        if (error) throw error;
        alert('Takvim etkinliği eklendi.');
        closeModal('addCalendarModal');
        e.target.reset();
        await loadCalendar();
    } catch (err) {
        console.error(err);
        alert('Takvim etkinliği eklenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function openEditCalendarModal(id) {
    const c = calendarList.find(cal => cal.id === id);
    if (!c) return;
    document.getElementById('editCalId').value = c.id;
    document.getElementById('editCalTitle').value = c.title;
    document.getElementById('editCalRange').value = c.range_label;
    document.getElementById('editCalColor').value = c.color || '#31A8AD';
    openModal('editCalendarModal');
}

document.getElementById('editCalendarForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = e.target.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
        const id = document.getElementById('editCalId').value;
        const calTable = await resolveTable('calendar_events', 'akademik_takvim');
        const updated = {
            title: document.getElementById('editCalTitle').value,
            range_label: document.getElementById('editCalRange').value,
            color: document.getElementById('editCalColor').value
        };
        const { error } = await supabase.from(calTable).update(updated).eq('id', id);
        if (error) throw error;
        alert('Takvim etkinliği güncellendi.');
        closeModal('editCalendarModal');
        await loadCalendar();
    } catch (err) {
        console.error(err);
        alert('Takvim etkinliği güncellenirken hata.');
    } finally {
        btn.disabled = false;
    }
});

async function deleteCalendar(id) {
    if (!confirm('Takvim etkinliğini silmek istiyor musunuz?')) return;
    try {
        const calTable = await resolveTable('calendar_events', 'akademik_takvim');
        const { error } = await supabase.from(calTable).delete().eq('id', id);
        if (error) throw error;
        alert('Takvim etkinliği silindi.');
        await loadCalendar();
    } catch (err) {
        console.error(err);
        alert('Takvim etkinliği silinirken hata.');
    }
}



// ==========================================
// HELPERS
// ==========================================
async function setupSelectListeners() {
    // Fill course select tags and student select tags when opening modals
    try {
        const cTable = await resolveTable('courses', 'dersler');
        const { data: courses } = await supabase.from(cTable).select('id, title').order('title');
        
        const pTable = await resolveTable('profiles', 'profiller');
        const { data: students } = await supabase.from(pTable).select('id, full_name').eq('role', 'Öğrenci').order('full_name');

        // Announcements Course selectors
        const annCourse = document.getElementById('annCourseId');
        const editAnnCourse = document.getElementById('editAnnCourseId');
        annCourse.innerHTML = '';
        editAnnCourse.innerHTML = '';

        // Assignments selectors
        const assignProfile = document.getElementById('assignProfileId');
        const assignCourse = document.getElementById('assignCourseId');
        const editAssignProfile = document.getElementById('editAssignProfileId');
        const editAssignCourse = document.getElementById('editAssignCourseId');

        assignProfile.innerHTML = '';
        assignCourse.innerHTML = '';
        editAssignProfile.innerHTML = '';
        editAssignCourse.innerHTML = '';

        if (courses) {
            courses.forEach(c => {
                const opt1 = document.createElement('option');
                opt1.value = c.id;
                opt1.textContent = c.title;
                annCourse.appendChild(opt1);

                const opt2 = opt1.cloneNode(true);
                editAnnCourse.appendChild(opt2);

                const opt3 = opt1.cloneNode(true);
                assignCourse.appendChild(opt3);

                const opt4 = opt1.cloneNode(true);
                editAssignCourse.appendChild(opt4);
            });
        }

        if (students) {
            students.forEach(s => {
                const opt1 = document.createElement('option');
                opt1.value = s.id;
                opt1.textContent = s.full_name;
                assignProfile.appendChild(opt1);

                const opt2 = opt1.cloneNode(true);
                editAssignProfile.appendChild(opt2);
            });
        }
    } catch (err) {
        console.error('Dropdown setup error:', err);
    }
}

// Modal Toggle Helpers
function openModal(id) {
    document.getElementById(id).classList.add('active');
}

function closeModal(id) {
    document.getElementById(id).classList.remove('active');
}

function toggleStudentFields(roleSelectId, fieldsContainerId) {
    const roleSelect = document.getElementById(roleSelectId);
    const container = document.getElementById(fieldsContainerId);
    if (!roleSelect) return;
    
    const prefix = roleSelectId.startsWith('new') ? 'new' : 'edit';
    const deptSelect = document.getElementById(prefix + 'Dept');
    const deptLabel = document.getElementById(prefix + 'DeptLabel');
    
    if (container) {
        if (roleSelect.value === 'Öğrenci') {
            container.style.display = 'grid';
        } else {
            container.style.display = 'none';
        }
    }
    
    if (deptSelect && deptLabel) {
        const role = roleSelect.value;
        const previousValue = deptSelect.value;
        
        // Bölüm ve Fakülte seçenekleri
        const departments = [
            'Bilgisayar Mühendisliği',
            'Yazılım Mühendisliği',
            'Elektrik-Elektronik Mühendisliği',
            'Endüstri Mühendisliği',
            'Makine Mühendisliği',
            'Matematik',
            'Fizik'
        ];
        
        const faculties = [
            'Mühendislik Fakültesi',
            'Fen Fakültesi',
            'İktisadi ve İdari Bilimler Fakültesi',
            'Mimarlık Fakültesi',
            'Rektörlük',
            'Öğrenci İşleri Daire Başkanlığı',
            'Bilgi İşlem Daire Başkanlığı'
        ];
        
        deptSelect.innerHTML = '';
        
        if (role === 'İdare' || role === 'Admin') {
            deptLabel.textContent = 'Fakülte';
            faculties.forEach(f => {
                const opt = document.createElement('option');
                opt.value = f;
                opt.textContent = f;
                deptSelect.appendChild(opt);
            });
        } else {
            deptLabel.textContent = 'Bölüm';
            departments.forEach(d => {
                const opt = document.createElement('option');
                opt.value = d;
                opt.textContent = d;
                deptSelect.appendChild(opt);
            });
        }
        
        // Eğer önceki seçili değer yeni listede de varsa koru
        if (previousValue) {
            const hasOption = Array.from(deptSelect.options).some(opt => opt.value === previousValue);
            if (hasOption) {
                deptSelect.value = previousValue;
            }
        }
    }
}

// Bind modal close buttons
document.querySelectorAll('.modal-close').forEach(btn => {
    btn.addEventListener('click', () => {
        btn.closest('.modal-overlay').classList.remove('active');
    });
});
window.addEventListener('click', (e) => {
    if (e.target.classList.contains('modal-overlay')) {
        e.target.classList.remove('active');
    }
});
window.openModal = openModal;
window.closeModal = closeModal;
window.openEditUserModal = openEditUserModal;
window.deleteUser = deleteUser;
window.openEditCourseModal = openEditCourseModal;
window.deleteCourse = deleteCourse;
window.openEditAnnouncementModal = openEditAnnouncementModal;
window.deleteAnnouncement = deleteAnnouncement;
window.openEditAssignmentModal = openEditAssignmentModal;
window.deleteAssignment = deleteAssignment;
window.openEditMenuModal = openEditMenuModal;
window.deleteMenu = deleteMenu;
window.openEditCalendarModal = openEditCalendarModal;
window.deleteCalendar = deleteCalendar;
