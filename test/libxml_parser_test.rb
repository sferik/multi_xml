require "test_helper"

begin
  require "multi_xml/parsers/libxml"
rescue LoadError
  # libxml-ruby is not available on every platform; tests that need it skip
end

# Tests LibXML parser behavior the shared parser tests don't pin down
class LibxmlParserTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "libxml-ruby not available on this platform" unless MultiXML::Parsers.const_defined?(:Libxml)
  end

  def test_parse_strips_namespaces_by_default
    modes = []
    record = lambda do |_node, mode:|
      modes << mode
      {}
    end

    MultiXML::Parsers::Libxml.stub(:node_to_hash, record) do
      MultiXML::Parsers::Libxml.parse(StringIO.new("<a/>"))
    end

    assert_equal [:strip], modes
  end
end
