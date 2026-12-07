require "test_helper"

begin
  require "multi_xml/parsers/ox"
rescue LoadError
  # ox is not available on Windows / JRuby; tests that need it skip
end

# Tests the empty attribute name that only the Ox parser accepts
class OxEmptyAttributeNameTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "ox not available on this platform" unless MultiXML::Parsers.const_defined?(:Ox)
    # See the TruffleRuby note in test/namespace_handling_test.rb
    skip "Ox attribute callbacks are unreliable on TruffleRuby" if truffleruby?
  end

  def test_parse_keeps_empty_name
    assert_equal({"a" => {"" => "x"}}, MultiXML.parse('<a ="x"/>', parser: :ox))
  end
end
