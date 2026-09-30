# frozen_string_literal: true
# encoding: UTF-8

require 'minitest/autorun'

class TagPaletteDialogUiTest < Minitest::Test
  HTML_PATH = File.expand_path('../rm_helper/ui/tag_palette_dialog.html', __dir__)
  DIALOG_PATH = File.expand_path('../rm_helper/ui/tag_palette_dialog.rb', __dir__)

  def setup
    @html = File.read(HTML_PATH, encoding: 'UTF-8')
  end

  def test_palette_entries_use_a_sliding_right_drawer_and_two_columns
    assert_includes @html, 'grid-template-columns: minmax(0, 1fr) 28px 352px;'
    assert_includes @html, 'grid-template-columns: minmax(0, 1fr) 28px 0px;'
    assert_includes @html, 'transition: grid-template-columns 180ms ease;'
    assert_includes @html, 'id="palette-toggle"'
    assert_includes @html, "paletteToggle.addEventListener('click', () => setPaletteOpen(!state.paletteOpen));"
    assert_includes @html, 'grid-template-columns: repeat(2, minmax(0, 1fr));'
    refute_includes @html, '<details id="palette-panel"'
  end

  def test_palette_entries_are_sorted_by_korean_name
    assert_includes @html, "a.name.localeCompare(b.name, 'ko')"
  end

  def test_building_type_uses_payload_default_and_still_highlights_missing_selection
    assert_includes @html, %q(<option value="">건축물 구분 선택</option>)
    assert_includes @html, 'const defaultGroup = state.groups.find((group) => group.name === payload.default_group);'
    assert_includes @html, 'state.palette = selectedGroup ? selectedGroup.name : (defaultGroup ? defaultGroup.name : null);'
    assert_includes @html, "paletteSelect.classList.toggle('needs-selection', !state.palette);"
    assert_includes @html, '#palette-select.needs-selection {'
    refute_includes @html, '건축물 구분을 선택해주세요'

    dialog_source = File.read(DIALOG_PATH, encoding: 'UTF-8')
    assert_includes dialog_source, 'default_group: default_palette_group'
  end

  def test_rm_picker_is_left_aligned_and_toolbar_controls_are_centered
    assert_match(/#toolbar\s*\{[^}]*justify-content:\s*flex-start;/m, @html)
    assert_match(/#rm-picker\s*\{[^}]*justify-content:\s*flex-start;/m, @html)
    assert_match(/#toolbar-main\s*\{[^}]*justify-content:\s*center;/m, @html)
    assert_match(/#toolbar\s*\{[^}]*background:\s*var\(--toolbar\);/m, @html)
    assert_match(/#status\s*\{[^}]*flex:\s*0 1 auto;/m, @html)
    assert_match(/\.tb-btn,\s*select\s*\{[^}]*height:\s*var\(--control-height\);/m, @html)
    assert_match(/#palette-select\s*\{[^}]*border-color:\s*var\(--border-strong\);[^}]*background:\s*var\(--surface-2\);/m, @html)
  end

  def test_empty_selection_message_explains_how_to_pin_rm_root
    assert_includes @html, '상단의 RM 그룹 선택에서 적용 대상을 지정하세요'
    refute_includes @html, '선택한 RM root에서 lev2 그룹을 찾지 못했습니다.'
  end

  def test_matching_can_be_reset_for_the_selected_palette
    assert_includes @html, %q(<button id="reset-matching-btn" class="tb-btn" type="button" disabled>Reset Matching</button>)
    assert_includes @html, "sketchup.resetMatching(JSON.stringify({ palette_group: state.palette }))"
    assert_includes @html, 'function receiveResetResult(result)'
  end

  def test_space_rows_show_floor_list_and_send_row_ids_for_pinned_apply
    assert_includes @html, "state.rows.map(rowMarkup).join('')"
    assert_includes @html, "(row.floors || []).join('  ')"
    assert_includes @html, "row_id: row.id"
    assert_includes File.read(DIALOG_PATH, encoding: 'UTF-8'), "'entity_ids' => row[:entity_ids]"
    assert_includes @html, "if (!row.rm_candidate) return { label: 'excluded', cls: 'off' };"
    refute_includes @html, 'groupedRows()'
  end

  def test_unified_palette_has_pin_search_and_direct_material_controls
    assert_includes @html, 'id="pin-btn"'
    assert_includes @html, 'id="pin-label"'
    assert_includes @html, 'id="entry-search"'
    assert_includes @html, 'id="selection-label"'
    assert_includes @html, 'id="direct-apply-btn"'
    assert_includes @html, 'id="direct-clear-btn"'
    assert_includes @html, 'sketchup.applyColor(JSON.stringify({ group: state.palette, entry: state.directEntry }))'
    assert_includes @html, 'sketchup.clearColor()'
    assert_includes @html, 'sketchup.rootOptions()'
    assert_includes @html, 'sketchup.chooseRoot(option.dataset.rootId)'
    assert_includes @html, 'id="rm-modal" role="dialog" aria-modal="true"'
    assert_includes @html, 'selectionLabel.hidden = Boolean(state.selection.root_selected);'
    assert_includes @html, "selectionLabel.title = (state.selection.paths || []).join('\\n');"
    refute_includes @html, 'Palette entries</div>'
    refute_includes @html, 'Fix RM'
    dialog_source = File.read(DIALOG_PATH, encoding: 'UTF-8')
    assert_includes dialog_source, "allowed[assignment['row_id'].to_s]"
    assert_includes dialog_source, "'entity_ids' => row[:entity_ids]"
    assert_includes dialog_source, '@material_service.clear_selection'
  end

  def test_palette_controls_have_reduced_vertical_spacing
    assert_match(/#palette-content\s*\{[^}]*padding:\s*4px 8px;/m, @html)
    assert_match(/#entry-search\s*\{[^}]*margin:\s*0 0 6px;/m, @html)
    assert_match(/#selection-label\s*\{[^}]*padding:\s*3px 0 2px;/m, @html)
    assert_match(/#direct-actions\s*\{[^}]*margin:\s*3px 0 0;/m, @html)
  end

  def test_space_rows_use_narrow_columns_and_show_full_floors_on_hover
    assert_match(/\.row\s*\{[^}]*grid-template-columns:\s*minmax\(90px, 1fr\) minmax\(64px, 0\.65fr\) 66px 196px;/m, @html)
    assert_match(/\.row\s*\{[^}]*gap:\s*4px;/m, @html)
    assert_match(/\.row\s*\{[^}]*padding:\s*5px 8px;/m, @html)
    assert_includes @html, '.row > div:first-child { min-width: 0; }'
    assert_match(/\.floor-list\s*\{[^}]*text-overflow:\s*ellipsis;[^}]*white-space:\s*nowrap;/m, @html)
    assert_includes @html, %q!class="floor-list" title="${escapeHtml((row.floors || []).join('  '))}"!
  end

  def test_only_floor_and_palette_selection_have_hover_tooltips
    assert_equal 1, @html.scan(/\btitle="/).length
    assert_equal 1, @html.scan(/\.title\s*=/).length
    assert_includes @html, %q!class="floor-list" title="${escapeHtml((row.floors || []).join('  '))}"!
    assert_includes @html, "selectionLabel.title = (state.selection.paths || []).join('\\n');"
  end

  def test_compact_window_keeps_wider_palette_and_direct_actions_at_bottom
    dialog_source = File.read(DIALOG_PATH, encoding: 'UTF-8')
    assert_includes dialog_source, 'WIDTH = 860'
    assert_includes dialog_source, 'min_width: 840'
    assert_match(/#palette-content\s*\{[^}]*width:\s*352px;[^}]*display:\s*flex;[^}]*flex-direction:\s*column;/m, @html)
    assert_match(/#entries\s*\{[^}]*flex:\s*1;[^}]*overflow-y:\s*auto;/m, @html)
    assert_match(/id="entries".*id="direct-status".*id="direct-actions".*id="direct-clear-btn".*id="direct-apply-btn"/m, @html)
  end

  def test_palette_combos_show_front_and_back_swatch_colors
    assert_includes @html, 'function swatchMarkup(entry) {'
    assert_includes @html, 'entry.faces.frontface.hex'
    assert_includes @html, 'entry.faces.backface && entry.faces.backface.hex'
    assert_includes @html, 'linear-gradient(to bottom right, ${front} 49.5%'
    assert_includes @html, '${swatchMarkup(selectedEntry)}'
    assert_includes @html, '${swatchMarkup(entry)}'
    assert_includes @html, 'aria-haspopup="listbox" aria-controls="entry-menu"'
    refute_includes @html, 'class="entry-select"'
  end

  def test_palette_and_combo_swatches_have_no_outline
    assert_match(/\.swatch\s*\{[^}]*border:\s*0;/m, @html)
  end

  def test_toolbar_divider_fills_green_as_apply_progresses
    assert_match(/#apply-progress\s*\{[^}]*background:\s*var\(--surface-2\);/m, @html)
    assert_match(/#apply-progress-fill\s*\{[^}]*background:\s*var\(--success\);/m, @html)
    assert_match(/id="apply-progress"[^>]*>\s*<div id="apply-progress-fill"/m, @html)
    assert_includes @html, 'progressFillEl.style.width = `${ratio * 100}%`;'
    assert_includes @html, 'function receiveProgress(progress)'
    assert_includes File.read(DIALOG_PATH, encoding: 'UTF-8'), "call_dialog('receiveProgress', { completed: completed, total: total })"
  end
end
