# encoding: UTF-8

module ULOL
  module RMHelper
    module UI
      class ColorDialog
        WIDTH = 680
        HEIGHT = 580
        TITLEBAR_ALLOWANCE = 44
        DEFAULTS_SECTION = 'ULOL.RMHelper'.freeze
        LAST_GROUP_KEY = 'last_group'.freeze
        LAST_SORT_KEY = 'last_sort'.freeze
        LAST_FLOORS_KEY = 'last_floors'.freeze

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
              scrollable: false,
              resizable: true,
              width: WIDTH,
              height: HEIGHT,
              style: ::UI::HtmlDialog::STYLE_UTILITY
            )
            dlg.set_html(html)
            register_callbacks(dlg)
            dlg
          end
        end

        def register_callbacks(dlg)
          dlg.add_action_callback('ready') { push_payload }
          dlg.add_action_callback('applyColor') do |_context, json|
            payload = JSON.parse(json)
            send_result(
              @service.apply(
                payload['group'],
                payload['entry'],
                payload['floor']
              )
            )
          end
          dlg.add_action_callback('syncSelection') do |_context, json|
            payload = JSON.parse(json)
            send_result(
              @service.sync_selection(
                payload['group'],
                payload['floor']
              )
            )
          end
          dlg.add_action_callback('clearColor') do
            send_result(@service.clear_selection)
          end
          dlg.add_action_callback('saveLastGroup') do |_context, group_name|
            save_last_group(group_name)
          end
          dlg.add_action_callback('saveLastSort') do |_context, sort_value|
            save_last_sort(sort_value)
          end
          dlg.add_action_callback('saveFloorState') do |_context, json|
            save_floor_state(JSON.parse(json))
          end
          dlg.add_action_callback('openConfigFile') do |_context, group_name|
            send_result(open_config_file(group_name))
          end
          dlg.add_action_callback('resizeToContent') do |_context, height|
            width, = dlg.get_size
            dlg.set_size(width || WIDTH, [[height.to_i + TITLEBAR_ALLOWANCE, 260].max, HEIGHT].min)
          end
        end

        def push_payload
          payload = @catalog.payload.merge(last_group: last_group, last_sort: last_sort, floor_states: floor_states)
          execute("window.RMColorHelper.init(#{JSON.generate(payload)})")
        end

        def send_result(result)
          execute("window.RMColorHelper.showResult(#{JSON.generate(result)})")
        end

        def execute(script)
          @dialog.execute_script(script) if @dialog
        end

        def last_group
          active_model.get_attribute(DEFAULTS_SECTION, LAST_GROUP_KEY, nil)
        end

        def last_sort
          active_model.get_attribute(DEFAULTS_SECTION, LAST_SORT_KEY, nil)
        end

        def save_last_group(group_name)
          group_name = group_name.to_s.strip
          return if group_name.empty?

          active_model.set_attribute(DEFAULTS_SECTION, LAST_GROUP_KEY, group_name)
        end

        def save_last_sort(sort_value)
          sort_value = sort_value.to_s.strip
          return unless %w[default asc desc].include?(sort_value)

          active_model.set_attribute(DEFAULTS_SECTION, LAST_SORT_KEY, sort_value)
        end

        def floor_states
          JSON.parse(active_model.get_attribute(DEFAULTS_SECTION, LAST_FLOORS_KEY, '{}').to_s)
        rescue StandardError
          {}
        end

        def save_floor_state(payload)
          group_name = payload['group'].to_s.strip
          return if group_name.empty?

          kind = payload['kind'].to_s == 'basement' ? 'basement' : 'ground'
          number = payload['number'].to_i
          number = 1 if number <= 0
          states = floor_states
          states[group_name] = { 'kind' => kind, 'number' => number }
          active_model.set_attribute(DEFAULTS_SECTION, LAST_FLOORS_KEY, JSON.generate(states))
        end

        def active_model
          Sketchup.active_model
        end

        def open_config_file(group_name)
          path = @catalog.config_path_for(group_name)
          return { ok: false, message: '설정 파일을 찾을 수 없습니다.' } unless path && File.exist?(path)

          ::UI.openURL(file_url(path))
          { ok: true, message: '설정 파일을 열었습니다.' }
        rescue StandardError => e
          { ok: false, message: e.message }
        end

        def file_url(path)
          "file:///#{path.tr('\\', '/').gsub(' ', '%20')}"
        end

        def html
          <<~HTML
            <!doctype html>
            <html lang="ko">
            <head>
              <meta charset="utf-8">
              <style>
                :root {
                  --bg:        #f4f6f9;
                  --surface:   #ffffff;
                  --border:    #e0e4eb;
                  --text-1:    #14202e;
                  --text-2:    #5a6473;
                  --text-3:    #9aa0aa;
                  --accent:    #1f6feb;
                  --success:   #1a7f4b;
                  --error:     #b91c1c;
                  --radius-md: 8px;
                  --radius-lg: 12px;
                  --radius-pill: 99px;
                }
                * { box-sizing: border-box; }
                body {
                  margin: 0;
                  display: flex;
                  flex-direction: column;
                  height: 100vh;
                  overflow: hidden;
                  color: var(--text-1);
                  background: var(--bg);
                  font-family: "Apple SD Gothic Neo", "Malgun Gothic", -apple-system, sans-serif;
                  font-size: 13px;
                  -webkit-font-smoothing: antialiased;
                }
                ::-webkit-scrollbar { width: 4px; }
                ::-webkit-scrollbar-track { background: transparent; }
                ::-webkit-scrollbar-thumb { background: #c5ccd6; border-radius: 2px; }
                ::-webkit-scrollbar-thumb:hover { background: #a0aab6; }
                .toolbar {
                  display: flex;
                  align-items: center;
                  gap: 8px;
                  padding: 10px 14px;
                  background: var(--surface);
                  border-bottom: 1px solid var(--border);
                  flex-shrink: 0;
                }
                .tab-strip {
                  display: flex;
                  gap: 3px;
                  flex: 1;
                }
                .btn-sync {
                  height: 28px;
                  min-width: 112px;
                  padding: 0 10px;
                  border: 1px solid var(--border);
                  border-radius: var(--radius-md);
                  background: var(--surface);
                  color: var(--text-1);
                  cursor: pointer;
                  flex-shrink: 0;
                  font: inherit;
                  font-size: 12px;
                  font-weight: 700;
                  white-space: nowrap;
                  transition: opacity 0.15s, background 0.12s;
                }
                .btn-sync:hover:not(:disabled) { background: var(--bg); }
                .btn-sync:disabled {
                  opacity: 0.22;
                  cursor: not-allowed;
                }
                .tab {
                  padding: 5px 14px;
                  border-radius: var(--radius-pill);
                  border: 1px solid var(--border);
                  background: transparent;
                  color: var(--text-2);
                  cursor: pointer;
                  font: inherit;
                  font-size: 12px;
                  font-weight: 700;
                  transition: background 0.12s, color 0.12s, border-color 0.12s;
                }
                .tab.active {
                  background: var(--text-1);
                  color: var(--surface);
                  border-color: var(--text-1);
                }
                .context-menu {
                  position: fixed;
                  z-index: 20;
                  display: none;
                  min-width: 148px;
                  padding: 4px;
                  border: 1px solid var(--border);
                  border-radius: var(--radius-md);
                  background: var(--surface);
                  box-shadow: 0 8px 22px rgba(20, 32, 46, 0.16);
                }
                .context-menu.show { display: block; }
                .context-menu button {
                  display: block;
                  width: 100%;
                  height: 28px;
                  padding: 0 9px;
                  border: none;
                  border-radius: 6px;
                  background: transparent;
                  color: var(--text-1);
                  cursor: pointer;
                  font: inherit;
                  font-size: 12px;
                  text-align: left;
                }
                .context-menu button:hover { background: var(--bg); }
                .btn-ghost {
                  padding: 5px 12px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: transparent;
                  color: var(--text-2);
                  cursor: pointer;
                  flex-shrink: 0;
                  font: inherit;
                  font-size: 12px;
                  font-weight: 600;
                  white-space: nowrap;
                }
                .btn-ghost:hover { background: var(--bg); }
                .status {
                  min-width: 0;
                  overflow: hidden;
                  flex-shrink: 1;
                  font-size: 11px;
                  opacity: 0;
                  text-overflow: ellipsis;
                  transition: opacity 0.2s ease;
                  white-space: nowrap;
                }
                .status.show { opacity: 1; }
                .status.ok { color: var(--success); }
                .status.error { color: var(--error); }
                .controls {
                  display: flex;
                  align-items: center;
                  gap: 6px;
                  padding: 8px 14px;
                  background: var(--surface);
                  border-bottom: 1px solid var(--border);
                  flex-shrink: 0;
                }
                .search-wrap {
                  position: relative;
                  flex: 1;
                }
                .search-wrap i {
                  position: absolute;
                  left: 10px;
                  top: 50%;
                  color: var(--text-3);
                  font-style: normal;
                  pointer-events: none;
                  transform: translateY(-50%);
                }
                .search-wrap i::before { content: '⌕'; }
                .search-wrap input {
                  width: 100%;
                  height: 30px;
                  padding: 0 10px 0 30px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: var(--bg);
                  color: var(--text-1);
                  font: inherit;
                  font-size: 12px;
                }
                .search-wrap input:focus {
                  outline: none;
                  border-color: #93b4d8;
                  background: var(--surface);
                }
                .sort-select {
                  height: 30px;
                  padding: 0 8px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: var(--bg);
                  color: var(--text-2);
                  cursor: pointer;
                  flex-shrink: 0;
                  font: inherit;
                  font-size: 12px;
                }
                .floor-controls {
                  display: flex;
                  align-items: center;
                  gap: 4px;
                  margin-left: auto;
                  flex-shrink: 0;
                }
                .floor-kind,
                .floor-number {
                  height: 30px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: var(--bg);
                  color: var(--text-2);
                  font: inherit;
                  font-size: 12px;
                }
                .floor-kind {
                  width: 58px;
                  padding: 0 4px;
                }
                .floor-number {
                  width: 52px;
                  padding: 0 6px;
                  text-align: right;
                }
                .grid-wrap {
                  flex: 1;
                  overflow-y: auto;
                  padding: 12px 14px;
                  background: var(--bg);
                }
                .patch-grid {
                  display: grid;
                  grid-template-columns: repeat(auto-fill, minmax(86px, 1fr));
                  gap: 4px;
                }
                .patch {
                  position: relative;
                  display: flex;
                  flex-direction: column;
                  align-items: flex-start;
                  justify-content: flex-end;
                  aspect-ratio: 16 / 9;
                  padding: 7px;
                  border: 1.5px solid rgba(0,0,0,0.82);
                  border-radius: var(--radius-lg);
                  cursor: pointer;
                  overflow: hidden;
                  text-align: left;
                  transition: transform 0.1s ease, border-color 0.12s ease;
                }
                .patch:hover { transform: scale(1.05); }
                .patch.active {
                  border-color: var(--text-1);
                  transform: scale(1.05);
                }
                .patch-name {
                  position: relative;
                  z-index: 1;
                  display: -webkit-box;
                  width: 100%;
                  overflow: hidden;
                  font-size: 11px;
                  font-weight: 600;
                  line-height: 1.25;
                  word-break: keep-all;
                  -webkit-box-orient: vertical;
                  -webkit-line-clamp: 2;
                }
                .back-pip {
                  position: absolute;
                  top: 7px;
                  right: 7px;
                  z-index: 1;
                  width: 14px;
                  height: 14px;
                  border-radius: 50%;
                  border: 1.5px solid rgba(255,255,255,0.75);
                  flex-shrink: 0;
                }
                .empty-msg {
                  grid-column: 1 / -1;
                  padding: 40px 0;
                  color: var(--text-3);
                  font-size: 13px;
                  text-align: center;
                }
                .footer {
                  display: flex;
                  align-items: stretch;
                  min-height: 64px;
                  background: var(--surface);
                  border-top: 1px solid var(--border);
                  flex-shrink: 0;
                  overflow: hidden;
                }
                .footer-info {
                  flex: 1;
                  display: flex;
                  flex-direction: column;
                  justify-content: center;
                  gap: 3px;
                  padding: 10px 14px;
                  min-width: 0;
                }
                .footer-swatch-row {
                  display: flex;
                  align-items: center;
                  gap: 7px;
                  min-width: 0;
                }
                .footer-swatch {
                  width: 18px;
                  height: 18px;
                  border-radius: 4px;
                  border: 1.5px solid rgba(0,0,0,0.12);
                  flex-shrink: 0;
                }
                .footer-name {
                  overflow: hidden;
                  color: var(--text-1);
                  font-size: 14px;
                  font-weight: 700;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                }
                .footer-meta {
                  overflow: hidden;
                  padding-left: 25px;
                  color: var(--text-3);
                  font-size: 11px;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                }
                .footer-actions {
                  display: flex;
                  align-items: center;
                  gap: 6px;
                  flex-shrink: 0;
                  padding-right: 14px;
                }
                .btn-clear,
                .btn-apply {
                  width: 82px;
                  height: 34px;
                  flex-shrink: 0;
                  border: 1px solid var(--border);
                  border-radius: var(--radius-md);
                  cursor: pointer;
                  font: inherit;
                  font-size: 13px;
                  font-weight: 700;
                  transition: opacity 0.15s;
                }
                .btn-clear {
                  background: var(--surface);
                  color: var(--text-2);
                }
                .btn-apply {
                  background: var(--text-1);
                  color: var(--surface);
                }
                .btn-clear:hover:not(:disabled),
                .btn-apply:hover:not(:disabled) { opacity: 0.80; }
                .btn-clear:disabled,
                .btn-apply:disabled {
                  opacity: 0.22;
                  cursor: not-allowed;
                }
              </style>
            </head>
            <body>
              <div id="groupContextMenu" class="context-menu">
                <button id="openConfigButton" type="button">Open config file</button>
              </div>
              <div class="toolbar">
                <div id="groupTabs" class="tab-strip"></div>
                <button id="syncButton" class="btn-sync">outliner 재구성</button>
                <div id="status" class="status"></div>
              </div>
              <div class="controls">
                <div class="search-wrap">
                  <i class="ti ti-search" aria-hidden="true"></i>
                  <input id="searchInput" type="search" placeholder="공간명 또는 재질명 검색">
                </div>
                <select id="sortSelect" class="sort-select">
                  <option value="default">기본</option>
                  <option value="asc">오름차순</option>
                  <option value="desc">내림차순</option>
                </select>
                <div class="floor-controls">
                  <select id="floorKind" class="floor-kind">
                    <option value="ground">지상</option>
                    <option value="basement">지하</option>
                  </select>
                  <input id="floorNumber" class="floor-number" type="number" min="1" max="999" step="1" value="1">
                </div>
              </div>
              <main class="grid-wrap">
                <div id="patchGrid" class="patch-grid"></div>
              </main>
              <footer class="footer">
                <div id="selectionInfo" class="footer-info"></div>
                <div class="footer-actions">
                  <button id="clearButton" class="btn-clear">제거</button>
                  <button id="applyButton" class="btn-apply" disabled>적용하기</button>
                </div>
              </footer>
              <script>
                const state = {
                  groups: [],
                  group: null,
                  entry: null,
                  query: '',
                  sort: 'default',
                  statusTimer: null,
                  requestedHeight: 0,
                  lastSavedGroup: null,
                  lastSavedSort: null,
                  floorStates: {},
                  floorKind: 'ground',
                  floorNumber: 1,
                  contextGroup: null
                };
                const toolbar = document.querySelector('.toolbar');
                const controls = document.querySelector('.controls');
                const gridWrap = document.querySelector('.grid-wrap');
                const footer = document.querySelector('.footer');
                const groupContextMenu = document.getElementById('groupContextMenu');
                const openConfigButton = document.getElementById('openConfigButton');
                const groupTabs = document.getElementById('groupTabs');
                const searchInput = document.getElementById('searchInput');
                const sortSelect = document.getElementById('sortSelect');
                const floorKind = document.getElementById('floorKind');
                const floorNumber = document.getElementById('floorNumber');
                const patchGrid = document.getElementById('patchGrid');
                const selectionInfo = document.getElementById('selectionInfo');
                const clearButton = document.getElementById('clearButton');
                const syncButton = document.getElementById('syncButton');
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

                  if (state.sort === 'asc') {
                    entries = entries.slice().sort((a, b) => a.name.localeCompare(b.name, 'ko'));
                  } else if (state.sort === 'desc') {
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
                  sortSelect.value = state.sort;
                  syncFloorControls();

                  patchGrid.innerHTML = entries.map((item) => patchMarkup(item)).join('');
                  if (group && entries.length === 0) {
                    patchGrid.innerHTML = '<div class="empty-msg">검색 결과가 없습니다.</div>';
                  }

                  const activePatch = patchGrid.querySelector('.patch.active');
                  if (activePatch) activePatch.scrollIntoView({ block: 'nearest' });
                  renderSelection(entry);
                  requestDialogHeight();
                }

                function patchMarkup(entry) {
                  const front = entry.faces.frontface;
                  const back = entry.faces.backface;
                  const textColor = readableTextColor(front);
                  return `
                    <button class="patch${entry.name === state.entry ? ' active' : ''}" data-entry="${escapeHtml(entry.name)}" style="background:${front.hex}; color:${textColor}">
                      <span class="patch-name">${escapeHtml(entry.name)}</span>
                      ${back ? `<span class="back-pip" style="background:${back.hex}"></span>` : ''}
                    </button>
                  `;
                }

                function renderSelection(entry) {
                  if (!entry) {
                    selectionInfo.innerHTML = '<span style="font-size:13px; color:var(--text-3)">패치를 선택하세요</span>';
                    applyButton.disabled = true;
                    return;
                  }

                  applyButton.disabled = false;
                  selectionInfo.innerHTML = `
                    <div class="footer-swatch-row">
                      <span class="footer-swatch" style="background:${entry.faces.frontface.hex}"></span>
                      ${entry.faces.backface ? `<span class="footer-swatch" style="background:${entry.faces.backface.hex}; margin-left:-8px; border-color:var(--surface)"></span>` : ''}
                      <span class="footer-name">${escapeHtml(entry.name)}</span>
                    </div>
                    <div class="footer-meta">${footerMeta(entry)}</div>
                  `;
                }

                function footerMeta(entry) {
                  const front = entry.faces.frontface;
                  const back = entry.faces.backface;
                  return back ? `Front ${front.hex} · Back ${back.hex}` : `${front.hex} · ${escapeHtml(front.material_name || '기본재질')}`;
                }

                function readableTextColor(face) {
                  const br = (face.red * 299 + face.green * 587 + face.blue * 114) / 1000;
                  return br >= 145 ? 'rgba(0,0,0,0.75)' : 'rgba(255,255,255,0.92)';
                }

                function requestDialogHeight() {
                  setTimeout(() => {
                    const gridStyle = getComputedStyle(gridWrap);
                    const gridPadding = parseFloat(gridStyle.paddingTop) + parseFloat(gridStyle.paddingBottom);
                    const desiredHeight = Math.ceil(
                      toolbar.offsetHeight +
                      controls.offsetHeight +
                      footer.offsetHeight +
                      patchGrid.scrollHeight +
                      gridPadding
                    );
                    if (Math.abs(desiredHeight - state.requestedHeight) < 2) return;

                    state.requestedHeight = desiredHeight;
                    sketchup.resizeToContent(desiredHeight);
                  }, 0);
                }

                function clearStatus() {
                  clearTimeout(state.statusTimer);
                  statusEl.textContent = '';
                  statusEl.className = 'status';
                }

                function saveCurrentGroup() {
                  if (!state.group || state.group === state.lastSavedGroup) return;
                  state.lastSavedGroup = state.group;
                  sketchup.saveLastGroup(state.group);
                }

                function saveCurrentSort() {
                  if (!state.sort || state.sort === state.lastSavedSort) return;
                  state.lastSavedSort = state.sort;
                  sketchup.saveLastSort(state.sort);
                }

                function floorForGroup(groupName) {
                  const floor = state.floorStates[groupName] || {};
                  const kind = floor.kind === 'basement' ? 'basement' : 'ground';
                  const number = Math.max(1, parseInt(floor.number || 1, 10) || 1);
                  return { kind, number };
                }

                function syncFloorControls() {
                  const floor = floorForGroup(state.group);
                  state.floorKind = floor.kind;
                  state.floorNumber = floor.number;
                  floorKind.value = state.floorKind;
                  floorNumber.value = String(state.floorNumber);
                }

                function currentFloor() {
                  return {
                    kind: state.floorKind === 'basement' ? 'basement' : 'ground',
                    number: Math.max(1, parseInt(state.floorNumber || 1, 10) || 1)
                  };
                }

                function saveCurrentFloor() {
                  if (!state.group) return;
                  const floor = currentFloor();
                  state.floorStates[state.group] = floor;
                  sketchup.saveFloorState(JSON.stringify({
                    group: state.group,
                    kind: floor.kind,
                    number: floor.number
                  }));
                }

                function showGroupContextMenu(event, groupName) {
                  event.preventDefault();
                  state.contextGroup = groupName;
                  groupContextMenu.classList.add('show');

                  const rect = groupContextMenu.getBoundingClientRect();
                  const left = Math.min(event.clientX, window.innerWidth - rect.width - 8);
                  const top = Math.min(event.clientY, window.innerHeight - rect.height - 8);
                  groupContextMenu.style.left = `${Math.max(8, left)}px`;
                  groupContextMenu.style.top = `${Math.max(8, top)}px`;
                }

                function hideGroupContextMenu() {
                  groupContextMenu.classList.remove('show');
                  state.contextGroup = null;
                }

                function escapeHtml(value) {
                  return String(value).replace(/[&<>"']/g, (ch) => ({
                    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
                  }[ch]));
                }

                function applySelected() {
                  if (!state.entry || applyButton.disabled) return;
                  applyButton.disabled = true;
                  clearButton.disabled = true;
                  syncButton.disabled = true;
                  sketchup.applyColor(JSON.stringify({
                    group: state.group,
                    entry: state.entry,
                    floor: currentFloor()
                  }));
                }

                function syncSelected() {
                  if (!state.group || syncButton.disabled) return;
                  applyButton.disabled = true;
                  clearButton.disabled = true;
                  syncButton.disabled = true;
                  sketchup.syncSelection(JSON.stringify({
                    group: state.group,
                    floor: currentFloor()
                  }));
                }

                function clearSelected() {
                  if (clearButton.disabled) return;
                  applyButton.disabled = true;
                  clearButton.disabled = true;
                  syncButton.disabled = true;
                  sketchup.clearColor();
                }

                groupTabs.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-group]');
                  if (!button) return;
                  hideGroupContextMenu();
                  clearStatus();
                  state.group = button.dataset.group;
                  state.entry = null;
                  saveCurrentGroup();
                  render();
                });

                groupTabs.addEventListener('contextmenu', (event) => {
                  const button = event.target.closest('button[data-group]');
                  if (!button) return;
                  showGroupContextMenu(event, button.dataset.group);
                });

                searchInput.addEventListener('input', () => {
                  clearStatus();
                  state.query = searchInput.value;
                  state.entry = null;
                  render();
                });

                sortSelect.addEventListener('change', () => {
                  clearStatus();
                  state.sort = sortSelect.value;
                  state.entry = null;
                  saveCurrentSort();
                  render();
                });

                floorKind.addEventListener('change', () => {
                  clearStatus();
                  state.floorKind = floorKind.value;
                  saveCurrentFloor();
                });

                floorNumber.addEventListener('change', () => {
                  clearStatus();
                  state.floorNumber = Math.max(1, parseInt(floorNumber.value || 1, 10) || 1);
                  floorNumber.value = String(state.floorNumber);
                  saveCurrentFloor();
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
                  clearStatus();
                  state.entry = button.dataset.entry;
                  render();
                  applySelected();
                });

                applyButton.addEventListener('click', () => {
                  applySelected();
                });

                syncButton.addEventListener('click', () => {
                  syncSelected();
                });

                clearButton.addEventListener('click', () => {
                  clearSelected();
                });

                openConfigButton.addEventListener('click', () => {
                  const groupName = state.contextGroup;
                  hideGroupContextMenu();
                  if (!groupName) return;
                  sketchup.openConfigFile(groupName);
                });

                document.addEventListener('click', (event) => {
                  if (event.target.closest('#groupContextMenu')) return;
                  hideGroupContextMenu();
                });

                document.addEventListener('keydown', (event) => {
                  if (event.key === 'Escape') hideGroupContextMenu();
                });

                window.addEventListener('resize', () => {
                  state.requestedHeight = 0;
                  hideGroupContextMenu();
                  requestDialogHeight();
                });

                window.RMColorHelper = {
                  init(payload) {
                    state.groups = payload.groups || [];
                    state.floorStates = payload.floor_states || {};
                    if (['default', 'asc', 'desc'].includes(payload.last_sort)) {
                      state.sort = payload.last_sort;
                    }
                    state.lastSavedSort = state.sort;
                    if (!state.group) {
                      const savedGroup = state.groups.find((group) => group.name === payload.last_group);
                      state.group = savedGroup ? savedGroup.name : (state.groups[0] && state.groups[0].name);
                      state.lastSavedGroup = state.group || null;
                    }
                    render();
                  },
                  showResult(result) {
                    applyButton.disabled = false;
                    clearButton.disabled = false;
                    syncButton.disabled = false;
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
