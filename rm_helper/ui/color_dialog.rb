# encoding: UTF-8

module ULOL
  module RMHelper
    module UI
      class ColorDialog
        WIDTH = 680
        HEIGHT = 580

        def initialize(catalog, service)
          @catalog = catalog
          @service = service
        end

        def show
          dialog.show
        end

        def visible?
          @dialog && @dialog.visible?
        rescue StandardError
          false
        end

        def close
          @dialog.close if visible?
          @dialog = nil
        end

        private

        def dialog
          @dialog ||= begin
            dlg = ::UI::HtmlDialog.new(
              dialog_title: 'RM Color Helper',
              preferences_key: 'ULOL.RMHelper.ColorDialog',
              scrollable: true,
              resizable: true,
              width: WIDTH,
              height: HEIGHT,
              style: ::UI::HtmlDialog::STYLE_DIALOG
            )
            dlg.set_html(html)
            register_callbacks(dlg)
            dlg
          end
        end

        def register_callbacks(dlg)
          dlg.add_action_callback('ready') { push_payload }
          dlg.add_action_callback('createAll') do |_context, group_name|
            send_result(@service.create_all(group_name.to_s))
          end
          dlg.add_action_callback('applyColor') do |_context, json|
            payload = JSON.parse(json)
            send_result(
              @service.apply(
                payload['group'],
                payload['entry']
              )
            )
          end
        end

        def push_payload
          execute("window.RMColorHelper.init(#{JSON.generate(@catalog.payload)})")
        end

        def send_result(result)
          execute("window.RMColorHelper.showResult(#{JSON.generate(result)})")
        end

        def execute(script)
          @dialog.execute_script(script) if @dialog
        end

        def html
          <<~HTML
            <!doctype html>
            <html lang="ko">
            <head>
              <meta charset="utf-8">
              <style>
                :root {
                  --bg: #f4f6f9;
                  --surface: #ffffff;
                  --border: #dde2ea;
                  --text-primary: #14202e;
                  --text-secondary: #5a6473;
                  --accent: #1f6feb;
                  --accent-hover: #1a5ecb;
                  --success: #1a7f4b;
                  --error: #b91c1c;
                  --active-bg: #e8f1fc;
                  --hover-bg: #f0f4f8;
                  --radius-sm: 4px;
                  --radius-md: 8px;
                  --radius-pill: 99px;
                  --shadow-sm: 0 1px 3px rgba(0,0,0,0.08);
                  --shadow-md: 0 4px 12px rgba(0,0,0,0.12);
                }
                * { box-sizing: border-box; }
                body {
                  margin: 0;
                  height: 100vh;
                  overflow: hidden;
                  color: var(--text-primary);
                  background: var(--bg);
                  font-family: "Apple SD Gothic Neo", "Malgun Gothic", -apple-system, sans-serif;
                  font-size: 13px;
                  -webkit-font-smoothing: antialiased;
                }
                ::-webkit-scrollbar { width: 6px; }
                ::-webkit-scrollbar-track { background: transparent; }
                ::-webkit-scrollbar-thumb { background: #c5ccd6; border-radius: 3px; }
                ::-webkit-scrollbar-thumb:hover { background: #a0aab6; }
                button, input, select {
                  height: 34px;
                  border: 1px solid var(--border);
                  border-radius: var(--radius-md);
                  background: var(--surface);
                  color: var(--text-primary);
                  font: inherit;
                }
                button {
                  cursor: pointer;
                  transition: background 0.12s ease, border-color 0.12s ease, color 0.12s ease, opacity 0.12s ease;
                }
                button:hover:not(:disabled) { background: var(--hover-bg); }
                button:disabled { opacity: 0.45; cursor: not-allowed; }
                .app {
                  display: grid;
                  grid-template-rows: auto auto 1fr auto;
                  height: 100vh;
                  min-width: 0;
                }
                .toolbar {
                  display: grid;
                  grid-template-columns: 1fr auto minmax(100px, 150px);
                  gap: 10px;
                  align-items: center;
                  padding: 10px 12px;
                  background: var(--surface);
                  border-bottom: 1px solid var(--border);
                  box-shadow: var(--shadow-sm);
                }
                .tab-strip {
                  display: flex;
                  gap: 4px;
                  min-width: 0;
                  overflow: hidden;
                }
                .tab {
                  min-width: 0;
                  height: 34px;
                  padding: 0 16px;
                  border-radius: var(--radius-pill);
                  background: transparent;
                  color: var(--text-secondary);
                  font-size: 13px;
                  font-weight: 700;
                  white-space: nowrap;
                }
                .tab.active {
                  background: var(--accent);
                  border-color: var(--accent);
                  color: var(--surface);
                }
                .outline {
                  padding: 0 12px;
                  border-color: var(--accent);
                  color: var(--accent);
                  font-weight: 700;
                }
                .status {
                  justify-self: end;
                  max-width: 150px;
                  overflow: hidden;
                  color: var(--text-secondary);
                  font-size: 12px;
                  opacity: 0;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                  transition: opacity 0.2s ease;
                }
                .status.show { opacity: 1; }
                .status.ok { color: var(--success); }
                .status.error { color: var(--error); }
                .controls {
                  display: grid;
                  grid-template-columns: 1fr 132px;
                  gap: 8px;
                  padding: 10px 12px;
                  background: var(--surface);
                  border-bottom: 1px solid var(--border);
                }
                .search-input { width: 100%; padding: 0 10px; }
                .sort-select {
                  width: 100%;
                  padding: 0 28px 0 10px;
                  font-size: 12px;
                  font-weight: 700;
                }
                .grid-wrap {
                  overflow-y: auto;
                  padding: 8px 12px 18px;
                }
                .patch-grid {
                  display: grid;
                  grid-template-columns: repeat(auto-fill, minmax(88px, 1fr));
                  gap: 10px;
                }
                .patch {
                  position: relative;
                  display: grid;
                  place-items: center;
                  aspect-ratio: 1 / 1;
                  min-height: 88px;
                  padding: 8px;
                  border: 2px solid rgba(0,0,0,0.12);
                  border-radius: var(--radius-md);
                  box-shadow: var(--shadow-sm);
                  overflow: hidden;
                  text-align: center;
                  transition: transform 0.12s ease, box-shadow 0.12s ease, outline-color 0.12s ease;
                }
                .patch:hover {
                  box-shadow: var(--shadow-md);
                  transform: translateY(-1px);
                }
                .patch.active {
                  outline: 3px solid var(--accent);
                  outline-offset: 2px;
                }
                .patch-name {
                  display: -webkit-box;
                  max-width: 100%;
                  overflow: hidden;
                  font-size: 15px;
                  font-weight: 800;
                  line-height: 1.2;
                  overflow-wrap: anywhere;
                  text-shadow: 0 1px 2px rgba(0,0,0,0.18);
                  -webkit-box-orient: vertical;
                  -webkit-line-clamp: 2;
                }
                .back-chip {
                  position: absolute;
                  right: 6px;
                  bottom: 6px;
                  width: 22px;
                  height: 22px;
                  border: 2px solid rgba(255,255,255,0.9);
                  border-radius: var(--radius-sm);
                  box-shadow: var(--shadow-sm);
                }
                .empty-list {
                  padding: 34px 12px;
                  color: var(--text-secondary);
                  text-align: center;
                }
                .footer {
                  display: grid;
                  grid-template-columns: 1fr auto;
                  gap: 12px;
                  align-items: center;
                  min-height: 64px;
                  padding: 10px 12px;
                  background: var(--surface);
                  border-top: 1px solid var(--border);
                  box-shadow: 0 -1px 3px rgba(0,0,0,0.06);
                }
                .selection {
                  min-width: 0;
                }
                .selection-name {
                  overflow: hidden;
                  font-size: 16px;
                  font-weight: 800;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                }
                .selection-meta {
                  margin-top: 3px;
                  overflow: hidden;
                  color: var(--text-secondary);
                  font-size: 11px;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                }
                .btn-apply {
                  min-width: 112px;
                  height: 40px;
                  padding: 0 18px;
                  border: 0;
                  border-radius: var(--radius-md);
                  background: var(--accent);
                  color: var(--surface);
                  font-size: 14px;
                  font-weight: 800;
                }
                .btn-apply:hover:not(:disabled) { background: var(--accent-hover); }
                .spec-details {
                  margin-top: 6px;
                }
                .spec-details summary {
                  color: var(--text-secondary);
                  font-size: 11px;
                  font-weight: 700;
                  cursor: pointer;
                  user-select: none;
                }
                .spec-body {
                  display: grid;
                  gap: 2px;
                  margin-top: 5px;
                  color: var(--text-secondary);
                  font-family: "SFMono-Regular", Consolas, monospace;
                  font-size: 10px;
                }
              </style>
            </head>
            <body>
              <div class="app">
                <div class="toolbar">
                  <div id="groupTabs" class="tab-strip"></div>
                  <button id="createAll" class="outline">재질 일괄 생성</button>
                  <div id="status" class="status"></div>
                </div>
                <div class="controls">
                  <input id="searchInput" class="search-input" type="search" placeholder="공간명 또는 재질명 검색">
                  <select id="sortSelect" class="sort-select">
                    <option value="default">기본정렬</option>
                    <option value="asc">오름차순</option>
                    <option value="desc">내림차순</option>
                  </select>
                </div>
                <main class="grid-wrap">
                  <div id="patchGrid" class="patch-grid"></div>
                </main>
                <footer class="footer">
                  <div id="selectionInfo" class="selection"></div>
                  <button id="applyButton" class="btn-apply" disabled>적용하기</button>
                </footer>
              </div>
              <script>
                const state = {
                  groups: [],
                  group: null,
                  entry: null,
                  query: '',
                  sortMode: 'default',
                  statusTimer: null,
                  applyButton: null
                };
                const groupTabs = document.getElementById('groupTabs');
                const searchInput = document.getElementById('searchInput');
                const sortSelect = document.getElementById('sortSelect');
                const patchGrid = document.getElementById('patchGrid');
                const selectionInfo = document.getElementById('selectionInfo');
                const applyButton = document.getElementById('applyButton');
                const statusEl = document.getElementById('status');

                function currentGroup() {
                  return state.groups.find((group) => group.name === state.group) || state.groups[0];
                }

                function currentEntry() {
                  const group = currentGroup();
                  if (!group) return null;
                  const entries = filteredEntries(group);
                  return entries.find((entry) => entry.name === state.entry) || entries[0] || null;
                }

                function filteredEntries(group) {
                  if (!group) return [];

                  const query = state.query.trim().toLowerCase();
                  let entries = group.entries.filter((entry) => {
                    if (!query) return true;
                    return searchableText(entry).includes(query);
                  });

                  if (state.sortMode === 'asc') {
                    entries = entries.slice().sort((a, b) => a.name.localeCompare(b.name, 'ko'));
                  } else if (state.sortMode === 'desc') {
                    entries = entries.slice().sort((a, b) => b.name.localeCompare(a.name, 'ko'));
                  }

                  return entries;
                }

                function searchableText(entry) {
                  const faces = Object.values(entry.faces || {});
                  const materialNames = faces.map((face) => face.material_name || '').join(' ');
                  return `${entry.name} ${materialNames}`.toLowerCase();
                }

                function render() {
                  const group = currentGroup();
                  state.group = group ? group.name : null;
                  const entry = currentEntry();
                  state.entry = entry ? entry.name : null;
                  const entries = filteredEntries(group);

                  groupTabs.innerHTML = state.groups.map((item) =>
                    `<button class="tab${item.name === state.group ? ' active' : ''}" data-group="${escapeHtml(item.name)}">${escapeHtml(item.name)}</button>`
                  ).join('');
                  searchInput.value = state.query;
                  sortSelect.value = state.sortMode;

                  patchGrid.innerHTML = entries.map((item) => patchMarkup(item)).join('');
                  if (group && entries.length === 0) {
                    patchGrid.innerHTML = '<div class="empty-list">검색 결과가 없습니다.</div>';
                  }

                  const activePatch = patchGrid.querySelector('.patch.active');
                  if (activePatch) activePatch.scrollIntoView({ block: 'nearest' });
                  renderSelection(entry);
                }

                function patchMarkup(entry) {
                  const front = entry.faces.frontface;
                  const back = entry.faces.backface;
                  const textColor = readableTextColor(front);
                  return `
                    <button class="patch${entry.name === state.entry ? ' active' : ''}" data-entry="${escapeHtml(entry.name)}" style="background:${front.hex}; color:${textColor}">
                      <span class="patch-name">${escapeHtml(entry.name)}</span>
                      ${back ? `<span class="back-chip" style="background:${back.hex}"></span>` : ''}
                    </button>
                  `;
                }

                function renderSelection(entry) {
                  if (!entry) {
                    selectionInfo.innerHTML = '<div class="selection-name">선택된 항목 없음</div><div class="selection-meta">패치를 선택하세요.</div>';
                    applyButton.disabled = true;
                    return;
                  }

                  applyButton.disabled = false;
                  selectionInfo.innerHTML = `
                    <div class="selection-name">${escapeHtml(entry.name)}</div>
                    <div class="selection-meta">${faceSummary(entry)}</div>
                    <details class="spec-details">
                      <summary>색상 상세 정보</summary>
                      <div class="spec-body">${specRows(entry)}</div>
                    </details>
                  `;
                }

                function faceSummary(entry) {
                  const front = entry.faces.frontface;
                  const back = entry.faces.backface;
                  return back ? `Front ${front.hex} · Back ${back.hex}` : `Front ${front.hex}`;
                }

                function specRows(entry) {
                  return ['frontface', 'backface'].filter((faceKey) => entry.faces[faceKey]).map((faceKey) => {
                    const color = entry.faces[faceKey];
                    const label = faceKey === 'frontface' ? 'Front' : 'Back';
                    return `<div>${label}: ${escapeHtml(color.material_name || '기본재질')} · ${color.hex} · rgb(${color.red}, ${color.green}, ${color.blue})</div>`;
                  }).join('');
                }

                function readableTextColor(color) {
                  const brightness = (color.red * 299 + color.green * 587 + color.blue * 114) / 1000;
                  return brightness >= 150 ? '#14202e' : '#ffffff';
                }

                function clearStatus() {
                  clearTimeout(state.statusTimer);
                  statusEl.textContent = '';
                  statusEl.className = 'status';
                }

                function escapeHtml(value) {
                  return String(value).replace(/[&<>"']/g, (ch) => ({
                    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
                  }[ch]));
                }

                function applySelected(button) {
                  if (!state.entry || button.disabled) return;
                  button.disabled = true;
                  state.applyButton = button;
                  sketchup.applyColor(JSON.stringify({
                    group: state.group,
                    entry: state.entry
                  }));
                }

                groupTabs.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-group]');
                  if (!button) return;
                  clearStatus();
                  state.group = button.dataset.group;
                  state.entry = null;
                  render();
                });

                searchInput.addEventListener('input', () => {
                  clearStatus();
                  state.query = searchInput.value;
                  state.entry = null;
                  render();
                });

                sortSelect.addEventListener('change', () => {
                  clearStatus();
                  state.sortMode = sortSelect.value;
                  state.entry = null;
                  render();
                });

                patchGrid.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-entry]');
                  if (!button) return;
                  clearStatus();
                  state.entry = button.dataset.entry;
                  render();
                });

                patchGrid.addEventListener('dblclick', (event) => {
                  const button = event.target.closest('button[data-entry]');
                  if (!button) return;
                  state.entry = button.dataset.entry;
                  render();
                  applySelected(applyButton);
                });

                applyButton.addEventListener('click', () => {
                  applySelected(applyButton);
                });

                document.getElementById('createAll').addEventListener('click', () => {
                  sketchup.createAll(state.group);
                });

                window.RMColorHelper = {
                  init(payload) {
                    state.groups = payload.groups || [];
                    if (!state.group && state.groups[0]) state.group = state.groups[0].name;
                    render();
                  },
                  showResult(result) {
                    if (state.applyButton) {
                      state.applyButton.disabled = false;
                      state.applyButton = null;
                    }
                    clearTimeout(state.statusTimer);
                    statusEl.textContent = result.message || '';
                    statusEl.className = `status show ${result.ok ? 'ok' : 'error'}`;
                    if (result.ok) {
                      state.statusTimer = setTimeout(() => {
                        statusEl.textContent = '';
                        statusEl.className = 'status';
                      }, 4000);
                    }
                    render();
                  }
                };

                sketchup.ready();
              </script>
            </body>
            </html>
          HTML
        end
      end
    end
  end
end
