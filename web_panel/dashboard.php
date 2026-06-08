<!DOCTYPE html>
<html lang="tr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>G-Kampüs - Yönetim Paneli</title>
    <link rel="stylesheet" href="css/style.css">
    <!-- Supabase JS -->
    <script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>
</head>
<body>

    <div class="dashboard-layout">
        <!-- Sidebar -->
        <aside class="sidebar glass-panel">
            <div class="brand">
                <div class="brand-icon">G</div>
                Kampüs Panel
            </div>
            
            <a href="#" class="nav-item active" data-target="dashboardTab">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="3" width="7" height="9"></rect><rect x="14" y="3" width="7" height="5"></rect><rect x="14" y="12" width="7" height="9"></rect><rect x="3" y="16" width="7" height="5"></rect></svg>
                Genel Özet
            </a>
            
            <a href="#" class="nav-item" data-target="usersTab" id="navUsers">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"></path><circle cx="9" cy="7" r="4"></circle><path d="M23 21v-2a4 4 0 0 0-3-3.87"></path><path d="M16 3.13a4 4 0 0 1 0 7.75"></path></svg>
                Kullanıcılar
            </a>

            <a href="#" class="nav-item" data-target="coursesTab">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"></path><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"></path></svg>
                Ders Yönetimi
            </a>
            
            <a href="#" class="nav-item" data-target="announcementsTab">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"></path><path d="M13.73 21a2 2 0 0 1-3.46 0"></path></svg>
                Duyurular
            </a>

            <a href="#" class="nav-item" data-target="assignmentsTab">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline><line x1="16" y1="13" x2="8" y2="13"></line><line x1="16" y1="17" x2="8" y2="17"></line><polyline points="10 9 9 9 8 9"></polyline></svg>
                Ödev Yönetimi
            </a>

            <a href="#" class="nav-item" data-target="menuTab" id="navMenu">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 2v20M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"></path></svg>
                Yemek Menüsü
            </a>

            <a href="#" class="nav-item" data-target="calendarTab" id="navCalendar">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="4" width="18" height="18" rx="2" ry="2"></rect><line x1="16" y1="2" x2="16" y2="6"></line><line x1="8" y1="2" x2="8" y2="6"></line><line x1="3" y1="10" x2="21" y2="10"></line></svg>
                Akademik Takvim
            </a>


            <div style="flex:1"></div>
            
            <a href="#" class="nav-item" style="color:var(--danger)" onclick="logout()" id="logoutBtn">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"></path><polyline points="16 17 21 12 16 7"></polyline><line x1="21" y1="12" x2="9" y2="12"></line></svg>
                Çıkış Yap
            </a>
        </aside>

        <!-- Main Content -->
        <main class="main-content">
            <header class="header">
                <div>
                    <h1 style="font-size:24px; font-weight:600;">Yönetim Masası</h1>
                    <p style="color: var(--text-muted); font-size:14px; margin-top:4px;">G-Kampüs sistem yönetimi portalı</p>
                </div>
                <div class="user-info">
                    <div style="text-align:right">
                        <div style="font-size:14px; font-weight:600" id="userNameDisplay">Yükleniyor...</div>
                        <div style="font-size:12px; color:var(--text-muted)" id="userRoleDisplay">Rol</div>
                    </div>
                    <div class="avatar" id="userAvatarDisplay">G</div>
                </div>
            </header>

            <!-- Dashboard Tab (Summary Stats) -->
            <div id="dashboardTab" class="tab-content active">
                <div class="stats-grid">
                    <div class="stat-card glass-panel">
                        <div class="stat-icon-container stat-icon-primary">
                            <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"></path><circle cx="9" cy="7" r="4"></circle></svg>
                        </div>
                        <div>
                            <div class="stat-label">Toplam Öğrenci</div>
                            <div class="stat-number" id="statStudentsCount">0</div>
                        </div>
                    </div>

                    <div class="stat-card glass-panel">
                        <div class="stat-icon-container stat-icon-secondary">
                            <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"></path><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"></path></svg>
                        </div>
                        <div>
                            <div class="stat-label">Toplam Ders</div>
                            <div class="stat-number" id="statCoursesCount">0</div>
                        </div>
                    </div>

                    <div class="stat-card glass-panel">
                        <div class="stat-icon-container stat-icon-success">
                            <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"></path></svg>
                        </div>
                        <div>
                            <div class="stat-label">Aktif Duyuru</div>
                            <div class="stat-number" id="statAnnouncementsCount">0</div>
                        </div>
                    </div>

                    <div class="stat-card glass-panel">
                        <div class="stat-icon-container stat-icon-danger">
                            <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                        </div>
                        <div>
                            <div class="stat-label">Bekleyen Ödev</div>
                            <div class="stat-number" id="statAssignmentsCount">0</div>
                        </div>
                    </div>


                </div>

                <div class="glass-panel" style="padding: 24px;">
                    <h2 style="font-size:18px; margin-bottom:16px;">Sistem Durumu</h2>
                    <p style="font-size:14px; color: var(--text-muted); line-height: 1.6;">
                        Tüm modüller Supabase veritabanı üzerinden realtime (eş zamanlı) olarak çalışmaktadır. Web panelinde yapılan güncellemeler mobil uygulamaya anında iletilmektedir. Sol taraftaki menüyü kullanarak işlemlere başlayabilirsiniz.
                    </p>
                </div>
            </div>

            <!-- Users Tab -->
            <div id="usersTab" class="tab-content">
                <div class="glass-panel" style="padding: 24px;">
                    <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:24px; flex-wrap:wrap; gap:12px;">
                        <h2 style="font-size:18px;">Kullanıcı Yönetimi</h2>
                        <button class="btn btn-primary" style="width:auto;" onclick="openModal('addUserModal')">
                            + Yeni Kullanıcı Ekle
                        </button>
                    </div>

                    <div class="search-bar-container">
                        <input type="text" id="userSearchInput" class="form-control search-input" placeholder="İsim veya Okul/Sicil Numarası ile ara...">
                        <select id="userRoleFilter" class="form-control" style="width: 180px;">
                            <option value="">Tüm Roller</option>
                            <option value="Öğrenci">Öğrenci</option>
                            <option value="Öğretim Görevlisi">Öğretim Görevlisi</option>
                            <option value="İdare">İdare</option>
                            <option value="Admin">Admin</option>
                        </select>
                    </div>
                    
                    <div class="table-container">
                        <table>
                            <thead>
                                <tr>
                                    <th>Ad Soyad</th>
                                    <th>Okul / Sicil No</th>
                                    <th>Rol</th>
                                    <th>Bölüm</th>
                                    <th>GPA</th>
                                    <th>İşlem</th>
                                </tr>
                            </thead>
                            <tbody id="usersTableBody">
                                <!-- JS Populated -->
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Courses Tab -->
            <div id="coursesTab" class="tab-content">
                <div class="glass-panel" style="padding: 24px;">
                    <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:24px;">
                        <h2 style="font-size:18px;">Ders Yönetimi</h2>
                        <button class="btn btn-primary" style="width:auto;" onclick="openModal('addCourseModal')">
                            + Yeni Ders Ekle
                        </button>
                    </div>

                    <div class="table-container">
                        <table>
                            <thead>
                                <tr>
                                    <th>Ders Kodu</th>
                                    <th>Ders Adı</th>
                                    <th>Öğretim Görevlisi</th>
                                    <th>Kredi</th>
                                    <th>ECTS</th>
                                    <th>İşlem</th>
                                </tr>
                            </thead>
                            <tbody id="coursesTableBody">
                                <!-- JS Populated -->
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Announcements Tab -->
            <div id="announcementsTab" class="tab-content">
                <div class="glass-panel" style="padding: 24px;">
                    <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:24px; flex-wrap:wrap; gap:12px;">
                        <h2 style="font-size:18px;">Duyuru Yönetimi</h2>
                        <button class="btn btn-primary" style="width:auto;" onclick="openModal('addAnnouncementModal')">
                            + Yeni Duyuru Yayınla
                        </button>
                    </div>

                    <div class="search-bar-container">
                        <select id="annScopeFilter" class="form-control" style="width: 220px;">
                            <option value="">Tüm Hedef Kitleler</option>
                            <option value="universite">Tüm Üniversite</option>
                            <option value="fakulte">Tüm Fakülte</option>
                            <option value="bolum">Bölüm</option>
                        </select>
                    </div>

                    <div class="table-container">
                        <table>
                            <thead>
                                <tr>
                                    <th>Başlık</th>
                                    <th>Kitle / Scope</th>
                                    <th>Ders ID</th>
                                    <th>Açıklama</th>
                                    <th>Yayınlanma Tarihi</th>
                                    <th>İşlem</th>
                                </tr>
                            </thead>
                            <tbody id="announcementsTableBody">
                                <!-- JS Populated -->
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Assignments Tab -->
            <div id="assignmentsTab" class="tab-content">
                <div class="glass-panel" style="padding: 24px;">
                    <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:24px;">
                        <h2 style="font-size:18px;">Ödev Yönetimi</h2>
                        <button class="btn btn-primary" style="width:auto;" onclick="openModal('addAssignmentModal')">
                            + Yeni Ödev Ata
                        </button>
                    </div>

                    <div class="table-container">
                        <table>
                            <thead>
                                <tr>
                                    <th>Ödev Başlığı</th>
                                    <th>Öğrenci</th>
                                    <th>Ders</th>
                                    <th>Son Teslim Tarihi</th>
                                    <th>Durum</th>
                                    <th>Tamamlandı</th>
                                    <th>İşlem</th>
                                </tr>
                            </thead>
                            <tbody id="assignmentsTableBody">
                                <!-- JS Populated -->
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Menu Tab -->
            <div id="menuTab" class="tab-content">
                <div class="glass-panel" style="padding: 24px;">
                    <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:24px;">
                        <h2 style="font-size:18px;">Yemekhane Menüsü Yönetimi</h2>
                        <button class="btn btn-primary" style="width:auto;" onclick="openModal('addMenuModal')">
                            + Günlük Menü Ekle
                        </button>
                    </div>

                    <div class="table-container">
                        <table>
                            <thead>
                                <tr>
                                    <th>Tarih</th>
                                    <th>Menü İçeriği</th>
                                    <th>İşlem</th>
                                </tr>
                            </thead>
                            <tbody id="menuTableBody">
                                <!-- JS Populated -->
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Calendar Tab -->
            <div id="calendarTab" class="tab-content">
                <div class="glass-panel" style="padding: 24px;">
                    <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:24px;">
                        <h2 style="font-size:18px;">Akademik Takvim Yönetimi</h2>
                        <button class="btn btn-primary" style="width:auto;" onclick="openModal('addCalendarModal')">
                            + Etkinlik Oluştur
                        </button>
                    </div>

                    <div class="table-container">
                        <table>
                            <thead>
                                <tr>
                                    <th>Etkinlik</th>
                                    <th>Tarih Aralığı</th>
                                    <th>Renk</th>
                                    <th>İşlem</th>
                                </tr>
                            </thead>
                            <tbody id="calendarTableBody">
                                <!-- JS Populated -->
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>


        </main>
    </div>

    <!-- Modals -->

    <!-- Add User Modal -->
    <div class="modal-overlay" id="addUserModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Yeni Kullanıcı Ekle</h2>
                <button class="modal-close" onclick="closeModal('addUserModal')">&times;</button>
            </div>
            <form id="addUserForm">
                <div class="form-row">
                    <div class="form-group">
                        <label>E-posta Adresi</label>
                        <input type="email" id="newEmail" class="form-control" required placeholder="örn: name@domain.com">
                    </div>
                    <div class="form-group">
                        <label>Şifre</label>
                        <input type="password" id="newPassword" class="form-control" required placeholder="En az 6 karakter">
                    </div>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Ad Soyad</label>
                        <input type="text" id="newName" class="form-control" required>
                    </div>
                    <div class="form-group">
                        <label>Okul No / Sicil Numarası</label>
                        <input type="text" id="newNumber" class="form-control" required>
                    </div>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Rol</label>
                        <select id="newRole" class="form-control" required>
                            <option value="Öğrenci">Öğrenci</option>
                            <option value="Öğretim Görevlisi">Öğretim Görevlisi</option>
                            <option value="İdare">İdare</option>
                        </select>
                    </div>
                    <div class="form-group">
                        <label id="newDeptLabel">Bölüm</label>
                        <select id="newDept" class="form-control" required></select>
                    </div>
                </div>
                <div class="form-row" id="newStudentFields">
                    <div class="form-group">
                        <label>Sınıf / Derece</label>
                        <input type="text" id="newGrade" class="form-control" placeholder="örn: 2. Sınıf veya Yönetici" value="1. Sınıf">
                    </div>
                    <div class="form-group">
                        <label>GPA (Not Ortalaması)</label>
                        <input type="number" step="0.01" id="newGpa" class="form-control" value="0.00" min="0" max="4">
                    </div>
                </div>
                <div class="form-group">
                    <label>Avatar Görsel URL (Avatar Path)</label>
                    <input type="text" id="newAvatarPath" class="form-control" placeholder="https://..." value="">
                </div>
                <div class="form-group">
                    <label>Biyografi (Bio)</label>
                    <textarea id="newBio" class="form-control" rows="3"></textarea>
                </div>
                <label class="form-checkbox">
                    <input type="checkbox" id="newNotifEnabled" checked>
                    <span>Bildirimler Aktif Olsun (Notifications Enabled)</span>
                </label>
                <button type="submit" class="btn btn-primary" style="margin-top:24px;">Kullanıcıyı Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Edit User Modal -->
    <div class="modal-overlay" id="editUserModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Kullanıcı Düzenle</h2>
                <button class="modal-close" onclick="closeModal('editUserModal')">&times;</button>
            </div>
            <form id="editUserForm">
                <input type="hidden" id="editUserId">
                <div class="form-row">
                    <div class="form-group">
                        <label>Ad Soyad</label>
                        <input type="text" id="editName" class="form-control" required>
                    </div>
                    <div class="form-group">
                        <label>Okul No / Sicil Numarası</label>
                        <input type="text" id="editNumber" class="form-control" readonly>
                    </div>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Rol</label>
                        <select id="editRole" class="form-control" required>
                            <option value="Öğrenci">Öğrenci</option>
                            <option value="Öğretim Görevlisi">Öğretim Görevlisi</option>
                            <option value="İdare">İdare</option>
                        </select>
                    </div>
                    <div class="form-group">
                        <label id="editDeptLabel">Bölüm</label>
                        <select id="editDept" class="form-control" required></select>
                    </div>
                </div>
                <div class="form-row" id="editStudentFields">
                    <div class="form-group">
                        <label>Sınıf / Derece</label>
                        <input type="text" id="editGrade" class="form-control">
                    </div>
                    <div class="form-group">
                        <label>GPA (Not Ortalaması)</label>
                        <input type="number" step="0.01" id="editGpa" class="form-control" min="0" max="4">
                    </div>
                </div>
                <div class="form-group">
                    <label>Avatar Görsel URL</label>
                    <input type="text" id="editAvatarPath" class="form-control">
                </div>
                <div class="form-group">
                    <label>Biyografi (Bio)</label>
                    <textarea id="editBio" class="form-control" rows="3"></textarea>
                </div>
                <label class="form-checkbox">
                    <input type="checkbox" id="editNotifEnabled">
                    <span>Bildirimler Aktif Olsun</span>
                </label>
                <button type="submit" class="btn btn-primary" style="margin-top:24px;">Güncellemeleri Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Add Course Modal -->
    <div class="modal-overlay" id="addCourseModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Yeni Ders Ekle</h2>
                <button class="modal-close" onclick="closeModal('addCourseModal')">&times;</button>
            </div>
            <form id="addCourseForm">
                <div class="form-group">
                    <label>Ders Kodu</label>
                    <input type="text" id="courseCode" class="form-control" required placeholder="örn: BIL101">
                </div>
                <div class="form-group">
                    <label>Ders Adı</label>
                    <input type="text" id="courseTitle" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Öğretim Görevlisi</label>
                    <input type="text" id="courseInstructor" class="form-control" required placeholder="örn: Dr. Selin Kaya">
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Kredi</label>
                        <input type="text" id="courseCredit" class="form-control" required placeholder="örn: 3">
                    </div>
                    <div class="form-group">
                        <label>ECTS</label>
                        <input type="text" id="courseEcts" class="form-control" required placeholder="örn: 5">
                    </div>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Ders Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Edit Course Modal -->
    <div class="modal-overlay" id="editCourseModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Dersi Düzenle</h2>
                <button class="modal-close" onclick="closeModal('editCourseModal')">&times;</button>
            </div>
            <form id="editCourseForm">
                <input type="hidden" id="editCourseId">
                <div class="form-group">
                    <label>Ders Kodu</label>
                    <input type="text" id="editCourseCode" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Ders Adı</label>
                    <input type="text" id="editCourseTitle" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Öğretim Görevlisi</label>
                    <input type="text" id="editCourseInstructor" class="form-control" required>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Kredi</label>
                        <input type="text" id="editCourseCredit" class="form-control" required>
                    </div>
                    <div class="form-group">
                        <label>ECTS</label>
                        <input type="text" id="editCourseEcts" class="form-control" required>
                    </div>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Değişiklikleri Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Add Announcement Modal -->
    <div class="modal-overlay" id="addAnnouncementModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Yeni Duyuru Yayınla</h2>
                <button class="modal-close" onclick="closeModal('addAnnouncementModal')">&times;</button>
            </div>
            <form id="addAnnouncementForm">
                <div class="form-group">
                    <label>Başlık</label>
                    <input type="text" id="annTitle" class="form-control" required>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Hedef Kitle (Scope)</label>
                        <select id="annScope" class="form-control" required>
                            <option value="universite">Tüm Üniversite (Herkes)</option>
                            <option value="fakulte">Tüm Fakülte</option>
                            <option value="bolum">Sadece Bölüm Öğrencileri</option>
                            <option value="ders">Sadece Belirli Ders Alanlar</option>
                        </select>
                    </div>
                    <div class="form-group" id="annCourseSelectGroup" style="display:none;">
                        <label>Ders Seçin</label>
                        <select id="annCourseId" class="form-control">
                            <!-- JS Populated -->
                        </select>
                    </div>
                </div>
                <div class="form-group">
                    <label>Mesaj İçeriği</label>
                    <textarea id="annDesc" class="form-control" rows="5" required></textarea>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Şimdi Gönder</button>
            </form>
        </div>
    </div>

    <!-- Edit Announcement Modal -->
    <div class="modal-overlay" id="editAnnouncementModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Duyuruyu Düzenle</h2>
                <button class="modal-close" onclick="closeModal('editAnnouncementModal')">&times;</button>
            </div>
            <form id="editAnnouncementForm">
                <input type="hidden" id="editAnnId">
                <div class="form-group">
                    <label>Başlık</label>
                    <input type="text" id="editAnnTitle" class="form-control" required>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Hedef Kitle (Scope)</label>
                        <select id="editAnnScope" class="form-control" required>
                            <option value="universite">Tüm Üniversite (Herkes)</option>
                            <option value="fakulte">Tüm Fakülte</option>
                            <option value="bolum">Sadece Bölüm Öğrencileri</option>
                            <option value="ders">Sadece Belirli Ders Alanlar</option>
                        </select>
                    </div>
                    <div class="form-group" id="editAnnCourseSelectGroup" style="display:none;">
                        <label>Ders Seçin</label>
                        <select id="editAnnCourseId" class="form-control">
                            <!-- JS Populated -->
                        </select>
                    </div>
                </div>
                <div class="form-group">
                    <label>Mesaj İçeriği</label>
                    <textarea id="editAnnDesc" class="form-control" rows="5" required></textarea>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Değişiklikleri Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Add Assignment Modal -->
    <div class="modal-overlay" id="addAssignmentModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Öğrenciye Ödev Ata</h2>
                <button class="modal-close" onclick="closeModal('addAssignmentModal')">&times;</button>
            </div>
            <form id="addAssignmentForm">
                <div class="form-group">
                    <label>Ödev Başlığı</label>
                    <input type="text" id="assignTitle" class="form-control" required placeholder="örn: Flutter UI Tasarımı">
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Öğrenci Seçin</label>
                        <select id="assignProfileId" class="form-control" required>
                            <!-- JS Populated -->
                        </select>
                    </div>
                    <div class="form-group">
                        <label>Ders Seçin</label>
                        <select id="assignCourseId" class="form-control" required>
                            <!-- JS Populated -->
                        </select>
                    </div>
                </div>
                <div class="form-group">
                    <label>Son Teslim Tarihi ve Saati (Deadline)</label>
                    <input type="datetime-local" id="assignDeadline" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Ödev Detayları / Açıklama</label>
                    <textarea id="assignDesc" class="form-control" rows="3"></textarea>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Durum (Status)</label>
                        <select id="assignStatus" class="form-control" required>
                            <option value="Aktif">Aktif</option>
                            <option value="Gecikmiş">Gecikmiş</option>
                            <option value="Tamamlandı">Tamamlandı</option>
                        </select>
                    </div>
                    <div class="form-group" style="display:flex; align-items:center;">
                        <label class="form-checkbox" style="margin-top:20px;">
                            <input type="checkbox" id="assignIsCompleted">
                            <span>Tamamlandı Olarak İşaretle (is_completed)</span>
                        </label>
                    </div>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Ödevi Ata</button>
            </form>
        </div>
    </div>

    <!-- Edit Assignment Modal -->
    <div class="modal-overlay" id="editAssignmentModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Ödevi Düzenle</h2>
                <button class="modal-close" onclick="closeModal('editAssignmentModal')">&times;</button>
            </div>
            <form id="editAssignmentForm">
                <input type="hidden" id="editAssignId">
                <div class="form-group">
                    <label>Ödev Başlığı</label>
                    <input type="text" id="editAssignTitle" class="form-control" required>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Öğrenci</label>
                        <select id="editAssignProfileId" class="form-control" required>
                            <!-- JS Populated -->
                        </select>
                    </div>
                    <div class="form-group">
                        <label>Ders</label>
                        <select id="editAssignCourseId" class="form-control" required>
                            <!-- JS Populated -->
                        </select>
                    </div>
                </div>
                <div class="form-group">
                    <label>Son Teslim Tarihi ve Saati</label>
                    <input type="datetime-local" id="editAssignDeadline" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Ödev Detayları / Açıklama</label>
                    <textarea id="editAssignDesc" class="form-control" rows="3"></textarea>
                </div>
                <div class="form-row">
                    <div class="form-group">
                        <label>Durum</label>
                        <select id="editAssignStatus" class="form-control" required>
                            <option value="Aktif">Aktif</option>
                            <option value="Gecikmiş">Gecikmiş</option>
                            <option value="Tamamlandı">Tamamlandı</option>
                        </select>
                    </div>
                    <div class="form-group" style="display:flex; align-items:center;">
                        <label class="form-checkbox" style="margin-top:20px;">
                            <input type="checkbox" id="editAssignIsCompleted">
                            <span>Tamamlandı Olarak İşaretle</span>
                        </label>
                    </div>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Değişiklikleri Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Add Menu Modal -->
    <div class="modal-overlay" id="addMenuModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Günlük Yemek Menüsü Ekle</h2>
                <button class="modal-close" onclick="closeModal('addMenuModal')">&times;</button>
            </div>
            <form id="addMenuForm">
                <div class="form-group">
                    <label>Tarih</label>
                    <input type="date" id="menuDate" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Menü Detayları (Maddeleri "•" veya yeni satır ile ayırabilirsiniz)</label>
                    <textarea id="menuTitle" class="form-control" rows="4" required placeholder="örn: Mercimek Çorbası • Tavuk Sote • Pilav • Ayran"></textarea>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Menü Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Edit Menu Modal -->
    <div class="modal-overlay" id="editMenuModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Menü Düzenle</h2>
                <button class="modal-close" onclick="closeModal('editMenuModal')">&times;</button>
            </div>
            <form id="editMenuForm">
                <input type="hidden" id="editMenuId">
                <div class="form-group">
                    <label>Tarih</label>
                    <input type="date" id="editMenuDate" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Menü Detayları</label>
                    <textarea id="editMenuTitle" class="form-control" rows="4" required></textarea>
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Değişiklikleri Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Add Calendar Event Modal -->
    <div class="modal-overlay" id="addCalendarModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Yeni Akademik Etkinlik Ekle</h2>
                <button class="modal-close" onclick="closeModal('addCalendarModal')">&times;</button>
            </div>
            <form id="addCalendarForm">
                <div class="form-group">
                    <label>Etkinlik Adı</label>
                    <input type="text" id="calTitle" class="form-control" required placeholder="örn: Bahar Şenliği">
                </div>
                <div class="form-group">
                    <label>Tarih Aralığı Etiketi</label>
                    <input type="text" id="calRange" class="form-control" required placeholder="örn: 12-15 Mayıs veya 16 Eylül">
                </div>
                <div class="form-group">
                    <label>Renk Kodu (HEX)</label>
                    <input type="color" id="calColor" class="form-control" style="height:50px; padding:4px;" value="#31A8AD">
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Etkinliği Kaydet</button>
            </form>
        </div>
    </div>

    <!-- Edit Calendar Event Modal -->
    <div class="modal-overlay" id="editCalendarModal">
        <div class="modal glass-panel">
            <div class="modal-header">
                <h2>Etkinliği Düzenle</h2>
                <button class="modal-close" onclick="closeModal('editCalendarModal')">&times;</button>
            </div>
            <form id="editCalendarForm">
                <input type="hidden" id="editCalId">
                <div class="form-group">
                    <label>Etkinlik Adı</label>
                    <input type="text" id="editCalTitle" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Tarih Aralığı Etiketi</label>
                    <input type="text" id="editCalRange" class="form-control" required>
                </div>
                <div class="form-group">
                    <label>Renk Kodu</label>
                    <input type="color" id="editCalColor" class="form-control" style="height:50px; padding:4px;">
                </div>
                <button type="submit" class="btn btn-primary" style="margin-top:16px;">Değişiklikleri Kaydet</button>
            </form>
        </div>
    </div>



    <!-- Scripts -->
    <script src="js/supabase-config.js"></script>
    <script src="js/auth.js"></script>
    <script src="js/dashboard.js"></script>
</body>
</html>
