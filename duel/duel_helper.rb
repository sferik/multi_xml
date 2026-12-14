# What the benchmarks share: the documents they parse, and the parser.
require_relative "documents"

# Auto-detection picks the first parser library already loaded, so which
# one a worker gets would depend on whether a backend benchmark loaded
# LibXML or Nokogiri before the first parse. Pin Ox, the one detection
# prefers, so every worker of both versions parses with the same backend.
MultiXML.parser = :ox
