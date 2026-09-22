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
    assert_includes @html, 'grid-template-columns: minmax(0, 1fr) 28px 332px;'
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

  def test_building_type_starts_unselected_and_highlights_select
    assert_includes @html, %q(<option value="">건축물 구분 선택</option>)
    assert_includes @html, "state.palette = selectedGroup ? selectedGroup.name : null;"
    assert_includes @html, "paletteSelect.classList.toggle('needs-selection', !state.palette);"
    assert_includes @html, '#palette-select.needs-selection {'
    refute_includes @html, '건축물 구분을 선택해주세요'
  end

  def test_toolbar_controls_are_centered_and_enlarged
    assert_match(/#toolbar\s*\{[^}]*justify-content:\s*center;/m, @html)
    assert_match(/#toolbar\s*\{[^}]*background:\s*var\(--toolbar\);/m, @html)
    assert_match(/#status\s*\{[^}]*flex:\s*0 1 auto;/m, @html)
    assert_match(/\.tb-btn,\s*select\s*\{[^}]*height:\s*30px;/m, @html)
    assert_match(/#palette-select\s*\{[^}]*border-color:\s*transparent;[^}]*background:\s*#48516f;/m, @html)
  end

  def test_empty_selection_message_explains_how_to_refresh
    assert_includes @html, 'RM 그룹을 선택하고 Refresh를 눌러주세요'
    refute_includes @html, '선택한 RM root에서 lev2 그룹을 찾지 못했습니다.'
  end

  def test_matching_can_be_reset_for_the_selected_palette
    assert_includes @html, %q(<button id="reset-matching-btn" class="tb-btn" type="button" disabled>Reset Matching</button>)
    assert_includes @html, "sketchup.resetMatching(JSON.stringify({ palette_group: state.palette }))"
    assert_includes @html, 'function receiveResetResult(result)'
  end

  def test_space_rows_show_floor_list_and_apply_all_entity_ids
    assert_includes @html, "state.rows.map(rowMarkup).join('')"
    assert_includes @html, "(row.floors || []).join('  ')"
    assert_includes @html, "entity_ids: row.entity_ids"
    assert_includes @html, "if (!row.rm_candidate) return { label: 'excluded', cls: 'off' };"
    refute_includes @html, 'groupedRows()'
  end

  def test_space_rows_use_compact_vertical_padding
    assert_match(/\.row\s*\{[^}]*padding:\s*5px 12px;/m, @html)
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
    assert_match(/#apply-progress\s*\{[^}]*background:\s*rgb\(89, 113, 172\);/m, @html)
    assert_match(/#apply-progress-fill\s*\{[^}]*background:\s*var\(--success\);/m, @html)
    assert_match(/id="apply-progress"[^>]*>\s*<div id="apply-progress-fill"/m, @html)
    assert_includes @html, 'progressFillEl.style.width = `${ratio * 100}%`;'
    assert_includes @html, 'function receiveProgress(progress)'
    assert_includes File.read(DIALOG_PATH, encoding: 'UTF-8'), "call_dialog('receiveProgress', { completed: completed, total: total })"
  end
end
