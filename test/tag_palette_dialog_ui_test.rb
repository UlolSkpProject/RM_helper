# frozen_string_literal: true
# encoding: UTF-8

require 'minitest/autorun'

class TagPaletteDialogUiTest < Minitest::Test
  HTML_PATH = File.expand_path('../rm_helper/ui/tag_palette_dialog.html', __dir__)

  def setup
    @html = File.read(HTML_PATH, encoding: 'UTF-8')
  end

  def test_palette_entries_are_collapsible_and_use_two_columns
    assert_includes @html, %q(<details id="palette-panel" open>)
    assert_includes @html, 'grid-template-columns: repeat(2, minmax(0, 1fr));'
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
end
