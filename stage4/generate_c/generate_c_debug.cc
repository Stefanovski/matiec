/*
 * Eurosonic IEC debug metadata for the C code generator.
 *
 * IDs are stable hashes of semantic source keys. A collision aborts code
 * generation instead of silently producing order-dependent debug symbols.
 */

#include <fstream>
#include <iomanip>
#include <map>
#include <sstream>
#include <string>

class generate_c_debug_c {
  public:
    struct pou_record_t {
      uint32_t id;
      std::string key;
      std::string name;
      std::string kind;
    };

    struct statement_record_t {
      uint32_t id;
      uint32_t pou_id;
      std::string key;
      std::string file;
      int line;
      int column;
      int end_line;
      int end_column;
      std::string kind;
    };

  private:
    std::map<uint32_t, std::string> registered_ids;
    std::map<uint32_t, pou_record_t> pous;
    std::map<uint32_t, statement_record_t> statements;

    static uint32_t fnv1a32(const std::string &value) {
      uint32_t hash = UINT32_C(2166136261);
      for (std::string::const_iterator it = value.begin(); it != value.end(); ++it) {
        hash ^= static_cast<unsigned char>(*it);
        hash *= UINT32_C(16777619);
      }
      return hash;
    }

    static uint64_t fnv1a64(const std::string &value, uint64_t hash) {
      for (std::string::const_iterator it = value.begin(); it != value.end(); ++it) {
        hash ^= static_cast<unsigned char>(*it);
        hash *= UINT64_C(1099511628211);
      }
      return hash;
    }

    static std::string upper_ascii(const char *value) {
      std::string result = value == NULL ? "" : value;
      for (std::string::iterator it = result.begin(); it != result.end(); ++it) {
        if ((*it >= 'a') && (*it <= 'z')) *it = static_cast<char>(*it - 'a' + 'A');
      }
      return result;
    }

    static std::string normalized_source_file(const char *value) {
      std::string result = value == NULL ? "" : value;
      for (std::string::iterator it = result.begin(); it != result.end(); ++it)
        if (*it == '\\') *it = '/';
      const std::string::size_type slash = result.find_last_of('/');
      if (slash != std::string::npos) result = result.substr(slash + 1);
      return result;
    }

    static std::string json_escape(const std::string &value) {
      std::ostringstream result;
      for (std::string::const_iterator it = value.begin(); it != value.end(); ++it) {
        switch (*it) {
          case '\\': result << "\\\\"; break;
          case '"':  result << "\\\""; break;
          case '\b': result << "\\b"; break;
          case '\f': result << "\\f"; break;
          case '\n': result << "\\n"; break;
          case '\r': result << "\\r"; break;
          case '\t': result << "\\t"; break;
          default:
            if (static_cast<unsigned char>(*it) < 0x20)
              result << "\\u" << std::hex << std::setw(4) << std::setfill('0')
                     << static_cast<unsigned int>(static_cast<unsigned char>(*it)) << std::dec;
            else
              result << *it;
            break;
        }
      }
      return result.str();
    }

    static std::string hex64(uint64_t value) {
      std::ostringstream result;
      result << std::hex << std::setw(16) << std::setfill('0') << value;
      return result.str();
    }

    uint32_t register_key(const std::string &key) {
      const uint32_t id = fnv1a32(key);
      if (id == 0) ERROR_MSG("IEC debug ID 0 is reserved (key '%s')", key.c_str());
      std::map<uint32_t, std::string>::const_iterator existing = registered_ids.find(id);
      if ((existing != registered_ids.end()) && (existing->second != key))
        ERROR_MSG("IEC debug ID collision 0x%08lx between '%s' and '%s'",
                  static_cast<unsigned long>(id), existing->second.c_str(), key.c_str());
      registered_ids[id] = key;
      return id;
    }

  public:
    uint32_t register_pou(symbol_c *name, const char *kind) {
      const char *raw_name = get_datatype_info_c::get_id_str(name);
      if (raw_name == NULL) ERROR_MSG("Unable to determine POU name for IEC debug metadata");
      const std::string normalized_name = upper_ascii(raw_name);
      const std::string key = std::string("pou-v1:") + kind + ":" + normalized_name;
      const uint32_t id = register_key(key);
      if (pous.find(id) == pous.end()) {
        pou_record_t record;
        record.id = id;
        record.key = key;
        record.name = normalized_name;
        record.kind = kind;
        pous[id] = record;
      }
      return id;
    }

    uint32_t register_statement(symbol_c *symbol, uint32_t pou_id, const char *kind) {
      if (symbol == NULL) ERROR_MSG("Missing AST node for IEC debug statement");
      const std::string file = normalized_source_file(symbol->first_file);
      std::ostringstream key;
      key << "stmt-v1:" << pou_id << ':' << file << ':'
          << symbol->first_line << ':' << symbol->first_column << ':'
          << symbol->last_line << ':' << symbol->last_column << ':' << kind;
      const uint32_t id = register_key(key.str());
      if (statements.find(id) == statements.end()) {
        statement_record_t record;
        record.id = id;
        record.pou_id = pou_id;
        record.key = key.str();
        record.file = file;
        record.line = symbol->first_line;
        record.column = symbol->first_column;
        record.end_line = symbol->last_line;
        record.end_column = symbol->last_column;
        record.kind = kind;
        statements[id] = record;
      }
      return id;
    }

    void write_json(const char *builddir) const {
      std::string path = builddir == NULL ? "." : builddir;
      if (!path.empty() && (path[path.size() - 1] != '/') && (path[path.size() - 1] != '\\')) path += '/';
      path += "program.debug.json";

      uint64_t build_hash = UINT64_C(14695981039346656037);
      for (std::map<uint32_t, std::string>::const_iterator it = registered_ids.begin(); it != registered_ids.end(); ++it) {
        build_hash = fnv1a64(it->second, build_hash);
        build_hash = fnv1a64("\n", build_hash);
      }

      std::ofstream output(path.c_str(), std::ios::out | std::ios::trunc);
      if (!output.is_open()) ERROR_MSG("Unable to write IEC debug metadata '%s'", path.c_str());

      output << "{\n"
             << "  \"format\": \"eurosonic-plc-debug\",\n"
             << "  \"version\": 1,\n"
             << "  \"id_algorithm\": \"fnv1a32\",\n"
             << "  \"build_id\": \"" << hex64(build_hash) << "\",\n"
             << "  \"pous\": [";
      bool first = true;
      for (std::map<uint32_t, pou_record_t>::const_iterator it = pous.begin(); it != pous.end(); ++it) {
        if (!first) output << ',';
        first = false;
        const pou_record_t &record = it->second;
        output << "\n    {\"id\": " << record.id
               << ", \"key\": \"" << json_escape(record.key) << "\""
               << ", \"name\": \"" << json_escape(record.name)
               << "\", \"kind\": \"" << json_escape(record.kind) << "\"}";
      }
      output << (pous.empty() ? "],\n" : "\n  ],\n") << "  \"statements\": [";
      first = true;
      for (std::map<uint32_t, statement_record_t>::const_iterator it = statements.begin(); it != statements.end(); ++it) {
        if (!first) output << ',';
        first = false;
        const statement_record_t &record = it->second;
        output << "\n    {\"id\": " << record.id
               << ", \"pou_id\": " << record.pou_id
               << ", \"key\": \"" << json_escape(record.key) << "\""
               << ", \"file\": \"" << json_escape(record.file)
               << "\", \"line\": " << record.line
               << ", \"column\": " << record.column
               << ", \"end_line\": " << record.end_line
               << ", \"end_column\": " << record.end_column
               << ", \"type\": \"" << json_escape(record.kind) << "\"}";
      }
      output << (statements.empty() ? "],\n" : "\n  ],\n")
             << "  \"variables\": [],\n"
             << "  \"instances\": []\n"
             << "}\n";
      if (!output.good()) ERROR_MSG("Unable to finish IEC debug metadata '%s'", path.c_str());
    }
};
