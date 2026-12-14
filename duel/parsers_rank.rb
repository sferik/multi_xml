# Whether MultiXML::PARSER_PREFERENCE, the order detection tries the
# parsers in, is still fastest first on this Ruby: `duel rank` measures
# each parser against every one after it, and fails where a later one is
# more than 10% faster.
#
# Every sample parses a document of each shape the old benchmark.rb
# parsed, and a parser is judged by the geometric mean of their times, so
# each shape counts the same. Each document takes about as long as the
# others to parse (half a millisecond with Ox), as Duel sizes a sample so
# that its quickest takes long enough to time: one far quicker than the
# rest would make each sample, and the rank, take many times longer.
require_relative "documents"

# The documents each parser is ranked on, and why one is left out.
module ParserRank
  # No typecasting, which is the same work whatever the parser, and the
  # feed's namespaces kept, as each parser handles them.
  OPTIONS = {typecast_xml_value: false}.freeze
  CASES = {
    "shallow" => [shallow_document(450), OPTIONS],
    "deep" => [deep_document(180), OPTIONS],
    "records" => [record_document(40), OPTIONS],
    "attributes" => [attribute_document(75), OPTIONS],
    "mixed" => [mixed_document(45), OPTIONS],
    "feed" => [feed_document(90), OPTIONS.merge(namespaces: :preserve).freeze],
    "catalog" => [catalog_document(25), OPTIONS]
  }.transform_values { |xml, options| [xml.freeze, options].freeze }.freeze

  # A parser's Java backend can fail on JRuby with a java.lang.Error (as
  # Oga's did, built against an older JRuby), which isn't a StandardError.
  FAILURES = if RUBY_ENGINE == "jruby"
    require "java"
    [StandardError, Java::JavaLang::Throwable].freeze
  else
    [StandardError].freeze
  end

  module_function

  def parser(name) = MultiXML.send(:resolve_parser, name)

  # Why this Ruby can't rank the parser +name+d, or nil where it can: it
  # loads, and parses a small document. (Ox crashes TruffleRuby in its
  # SAX callbacks, so it's left out there, as detection leaves it out.
  # Whether each parser parses every document right is the tests' to
  # say.)
  def missing(name)
    return "detection leaves it out on #{RUBY_ENGINE}" if MultiXML.send(:skip_on_platform?, name)

    MultiXML.parse(tiny_document, **OPTIONS, parser: parser(name))
    nil
  rescue MultiXML::ParserLoadError, *FAILURES => e
    "#{e.class}: #{e.message.lines.first&.chomp}"
  end
end

# On JRuby and TruffleRuby, the process's CPU time, not the thread's:
# their garbage collectors run on threads of their own, and a parser that
# allocates more should pay for that. (On CRuby, Duel holds the collector
# off during each sample, so neither clock counts it.)
duel_rank "parsers", order: MultiXML::PARSER_PREFERENCE.map(&:last), skip: ParserRank.method(:missing),
  cases: ParserRank::CASES, limit: 1.10, cpu: (RUBY_ENGINE == "ruby") ? :thread : :process do |name, (xml, options)|
  once { @parser = ParserRank.parser(name) }
  MultiXML.parse(xml, **options, parser: @parser)
end
