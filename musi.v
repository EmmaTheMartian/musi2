module main

import os
import lang as musi

fn main() {
	text := os.read_file(os.args[1]) or {
		eprintln('error: failed to read file `${os.args[1]}`')
		exit(1)
	}

	mut parser := musi.get_parser(os.args[1], text)

	ast := parser.parse_program() or {
		eprintln('\x1b[31merror while parsing:\x1b[0m ${err}')
		parser.print_token_highlight(parser.cur_tok)
		exit(1)
	}
	for node in ast {
		println(node)
	}
}
