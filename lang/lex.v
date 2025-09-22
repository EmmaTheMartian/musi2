module lang

// import encoding.utf8

pub struct Lexer {
pub:
	source string @[required]
	file   string @[required]
pub mut:
	start     int
	pos       int
	line      int = 1
	col       int = 1
}

pub enum TokenKind {
	none
	error

	string
	number
	true
	false
	null
	ident

	kw_let
	kw_do
	kw_end
	kw_macro
	kw_fn
	kw_if
	kw_else
	kw_while
	kw_return
	kw_and
	kw_or
	kw_not

	comma
	semi
	oparen
	cparen
	obracket
	cbracket
	obrace
	cbrace

	op_add
	op_sub
	op_mul
	op_div
	op_mod
	op_eq
	op_neq
	op_gteq
	op_lteq
	op_gt
	op_lt
	op_assign
	op_dot
	op_colon
	op_pipe
}

pub struct Token {
pub:
	kind TokenKind
	pos  int
	len  int
	line int
	col  int
}

pub fn (token Token) get_text(lexer &Lexer) string {
	return lexer.source.substr(token.pos, token.pos + token.len)
}

pub fn (token Token) to_str(lexer &Lexer) string {
	return '[${token.kind}:\'${token.get_text(lexer)}\' ${token.len} ${token.line}:${token.col}]'
}

// get_line gets the lines at the given range, this will
// use split_lines() on all of the source code, meaning
// you should avoid using this excessively or it will have
// a performance toll.
pub fn (l &Lexer) get_lines(from int, to int) []string {
	lines := l.source.split_into_lines()
	from2 := if from < 0 { 1 } else { from }
	to2 := if to > lines.len { lines.len } else { to }
	return lines[from2..to2]
}

fn (mut l Lexer) make_token(kind TokenKind) Token {
	return Token{
		kind: kind
		pos:  l.start
		len:  l.pos - l.start
		line: l.line
		col:  l.col
	}
}

fn (mut l Lexer) is_done() bool {
	return l.pos >= l.source.len
}

@[inline]
fn (mut l Lexer) advance() {
	l.pos++
	l.col++
}

fn (mut l Lexer) skip_whitespace() {
	mut ch := l.source[l.pos] or { `\0` }
	for {
		match ch {
			` `, `\t`, `\f`, `\r` {
				l.advance()
				ch = l.source[l.pos] or { `\0` }
			}
			`\n` {
				l.advance()
				ch = l.source[l.pos] or { `\0` }
				l.line++
				l.col = 1
			}
			`\0` {
				return
			}
			`#` {
				for ch != `\n` {
					l.advance()
					ch = l.source[l.pos] or { `\0` }
				}
			}
			else {
				return
			}
		}
	}
}

@[inline]
fn is_ident_start_ch(ch u8) bool {
	return ch.is_letter() || ch == `_` || ch == `$` || ch == `@` || ch == `?`
}

pub fn (mut l Lexer) next() ?Token {
	l.skip_whitespace()

	l.start = l.pos
	mut ch := l.source[l.pos] or { return none }
	l.advance()
	next_ch := l.source[l.pos] or { `\0` }

	mut kind := TokenKind.none

	match ch {
		// vfmt off
		`(` { kind = .oparen }
		`)` { kind = .cparen }
		`[` { kind = .obracket }
		`]` { kind = .cbracket }
		`{` { kind = .obrace }
		`}` { kind = .cbrace }
		`;` { kind = .semi }
		`,` { kind = .comma }
		`.` { kind = .op_dot }
		`:` { kind = .op_colon }
		// vfmt on
		`=` {
			if next_ch == `=` {
				l.advance()
				kind = .op_eq
			} else {
				kind = .op_assign
			}
		}
		`-` {
			if next_ch == `>` {
				l.advance()
				kind = .op_pipe
			} else {
				kind = .op_sub
			}
		}
		// vfmt off
		`+` { kind = .op_add }
		`*` { kind = .op_mul }
		`/` { kind = .op_div }
		`%` { kind = .op_mod }
		// vfmt on
		`!` {
			if next_ch == `=` {
				l.advance()
				kind = .op_neq
			}
		}
		`>` {
			if next_ch == `=` {
				l.advance()
				kind = .op_gteq
			} else {
				kind = .op_gt
			}
		}
		`<` {
			if next_ch == `=` {
				l.advance()
				kind = .op_lteq
			} else {
				kind = .op_lt
			}
		}
		`\0` {
			return none
		}
		else {}
	}

	if kind != .none {
		return l.make_token(kind)
	}

	if ch == `"` || ch == `'` {
		end := ch // remember the character so we know which one to stop at
		for {
			ch2 := l.source[l.pos]
			if ch2 == `\\` {
				l.advance()
				l.advance()
				continue
			} else if ch2 == end {
				l.advance()
				break
			}
			l.advance()
		}
		return l.make_token(.string)
	} else if is_ident_start_ch(ch) {
		mut peek := l.source[l.pos] or { `\0` }
		for is_ident_start_ch(peek) || peek.is_digit() {
			peek = l.source[l.pos + 1] or { `\0` }
			l.advance()
		}
		tok := l.make_token(.ident)
		return Token{
			...tok
			kind: match tok.get_text(l) {
				// vfmt off
				'let' { .kw_let }
				'do' { .kw_do }
				'end' { .kw_end }
				'macro' { .kw_macro }
				'fn' { .kw_fn }
				'if' { .kw_if }
				'else' { .kw_else }
				'while' { .kw_while }
				'return' { .kw_return }
				'and' { .kw_and }
				'or' { .kw_or }
				'not' { .kw_not }
				else { tok.kind }
				// vfmt on
			}
		}
	} else if ch.is_digit() {
		mut peek := l.source[l.pos] or { `\0` }
		for peek.is_digit() || peek == `_` {
			peek = l.source[l.pos + 1] or { `\0` }
			l.advance()
		}
		if peek == `.` {
			l.advance()
			peek = l.source[l.pos] or { `\0` }
			for peek.is_digit() || peek == `_` {
				peek = l.source[l.pos + 1] or { `\0` }
				l.advance()
			}
		}
		return l.make_token(.number)
	}

	return l.make_token(.error)
}
