# encoding: UTF-8

require 'sketchup.rb'
require 'extensions.rb'

module ULOL
  module RMHelper
    set_constant = lambda do |name, value|
      remove_const(name) if const_defined?(name, false)
      const_set(name, value)
    end

    set_constant.call(:RM_HELPER_DICT, 'RM_Space'.freeze)
    set_constant.call(:RM_HELPER_LEGACY_DICT, 'RM_helper'.freeze)
    set_constant.call(:RM_HELPER_SPACE_TYPE_KEY, 'SpaceType'.freeze)
    set_constant.call(:RM_HELPER_GROUP_KEY, 'GroupName'.freeze)
    set_constant.call(:RM_HELPER_ENTRY_KEY, 'EntryName'.freeze)

    set_constant.call(:EXTENSION_NAME, 'RM Palette'.freeze)
    set_constant.call(:EXTENSION_VERSION, '1.0.4'.freeze)
    set_constant.call(:EXTENSION_CREATOR, 'DKIM'.freeze)
    set_constant.call(:EXTENSION_COPYRIGHT, '2026 ULOL'.freeze)
    set_constant.call(:EXTENSION_DESCRIPTION, 'RM 공간 별 재질 적용 도구'.freeze)
    set_constant.call(
      :EXTENSION,
      SketchupExtension.new(
        EXTENSION_NAME,
        File.join(__dir__, 'rm_helper', 'core')
      )
    )
    EXTENSION.description = EXTENSION_DESCRIPTION
    EXTENSION.version = EXTENSION_VERSION
    EXTENSION.creator = EXTENSION_CREATOR
    EXTENSION.copyright = EXTENSION_COPYRIGHT

    Sketchup.register_extension(EXTENSION, true)
  end
end
