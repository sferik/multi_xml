require "test_helper"

begin
  require "multi_xml/parsers/oga"
rescue LoadError
  # oga is not available on every platform; tests that need it skip
end

# Tests Oga parser behavior the shared parser tests don't pin down
class OgaParserTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "oga not available on this platform" unless MultiXML::Parsers.const_defined?(:Oga)
  end

  def test_parse_strips_namespaces_by_default
    modes = []
    record = lambda do |_node, mode:|
      modes << mode
      {}
    end

    MultiXML::Parsers::Oga.stub(:node_to_hash, record) { parse("<a/>") }

    assert_equal [:strip], modes
  end

  def test_keeps_an_undeclared_prefix_when_preserving_namespaces
    assert_equal({"q:x" => {"q:a" => "1"}}, parse('<q:x q:a="1"/>', namespaces: :preserve))
  end

  def test_collects_three_colliding_attributes_in_document_order
    xml = '<r xmlns:a="urn:a" xmlns:b="urn:b" id="1" a:id="2" b:id="3"/>'

    assert_equal({"r" => {"id" => %w[1 2 3]}}, parse(xml))
  end

  private

  def parse(xml, **)
    MultiXML::Parsers::Oga.parse(StringIO.new(xml), **)
  end
end
