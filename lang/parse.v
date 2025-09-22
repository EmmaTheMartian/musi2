module lang

@[noinit]
pub struct Parser {
pub mut:
	lexer    Lexer
	prev_tok Token
	cur_tok  Token
	next_tok Token
	done     bool
}

pub fn get_parser(file string, text string) Parser {
	mut parser := Parser{
		lexer: Lexer{
			source: text
			file:   file
		}
	}

	parser.advance()

	return parser
}

pub fn (p Parser) print_token_highlight(token Token) {
	lines := p.lexer.get_lines(token.line - 2, token.line + 1)
	mut l := token.line - 1
	for i, line in lines {
		println('${l+i:4} | ' + line.replace('\t', ' '))
		if i == 1 {
			println('     | ' + (' '.repeat(token.col - token.len - 1)) + '\x1b[31m' + ('~'.repeat(token.len)) + '\x1b[0m')
		}
	}
	println('\x1b[34merror token:\x1b[0m ${token.to_str(p.lexer)}') // TODO: this is debug info, this should be removed for release
}

pub fn (p Parser) err_expected_token_of_kind(source ?string, expected_kind TokenKind) string {
	tok := p.next_tok
	mut err := if source != none { 'while parsing ${source}: ' } else { '' }
	err += 'expected token of kind .${expected_kind} but got \'${tok.get_text(p.lexer)}\' (.${tok.kind}) at ${p.lexer.file}:${tok.line}:${tok.col}'
	return err
}

pub fn (p Parser) err_unexpected_token(source ?string) string {
	tok := p.next_tok
	mut err := if source != none { 'while parsing ${source}: ' } else { '' }
	err += 'unexpected token \'${tok.get_text(p.lexer)}\' (.${tok.kind}) at ${p.lexer.file}:${tok.line}:${tok.col}'
	return err
}

pub fn (p Parser) err_unexpected_eof(source ?string, start Token) string {
	mut err := if source != none { 'while parsing ${source}: ' } else { '' }
	err += 'unexpected eof (started at: ${p.lexer.file}:${start.line}:${start.col}'
	return err
}

pub fn (p Parser) err_expected_statement(where Token) string {
	return 'expected statement but got \'${where.get_text(p.lexer)}\' at ${p.lexer.file}:${where.line}:${where.col}'
}

pub fn (mut p Parser) advance() {
	p.prev_tok = p.cur_tok
	p.cur_tok = p.next_tok
	p.next_tok = p.lexer.next() or {
		p.done = true
		return
	}
}

pub fn (p &Parser) peek(kind TokenKind) bool {
	return p.next_tok.kind == kind
}

pub fn (mut p Parser) accept(kind TokenKind) bool {
	if p.peek(kind) {
		p.advance()
		return true
	}
	return false
}

pub fn (mut p Parser) expect(source ?string, kind TokenKind) ! {
	if !p.accept(kind) {
		return error(p.err_expected_token_of_kind(source, kind))
	}
}

@[inline]
fn (mut p Parser) parse_while() !INode {
	cond := p.parse_expression() or { return err }
	expr := p.parse_expression() or { return err }
	if expr !is NodeBlock {
		return error('while loops must have a do/end block')
	}
	return NodeStatWhile{cond, expr}
}

@[inline]
fn (mut p Parser) parse_return() !INode {
	expr := p.parse_expression() or { return err }
	return NodeStatReturn{expr}
}

pub fn (mut p Parser) parse_statement() !INode {
	if p.accept(.kw_while) {
		return p.parse_while() or { return err }
	} else if p.accept(.kw_return) {
		return p.parse_return() or { return err }
	} else {
		return p.parse_expression() or {
			return error(p.err_expected_statement(p.cur_tok))
		}
	}
}

@[params]
pub struct ParseExpressionOpts {
pub:
	prec Precedence = .@none
}

pub fn (mut p Parser) parse_expression(opts ParseExpressionOpts) !INode {
	p.advance()

	mut left := INode(NodeNone{})
	for parselet in prefix_ops {
		if p.cur_tok.kind == parselet.token {
			left = parselet.parse(mut p) or { return err }
			break
		}
	}
	if mut left is NodeNone {
		return error('expected expression but got \'${p.next_tok.get_text(p.lexer)}\' (${p.next_tok.kind}) at ${p.lexer.file}:${p.next_tok.line}:${p.next_tok.col}')
	}

	mut prec := opts.prec
	for int(prec) < int(p.get_precedence()) {
		p.advance()
		for parselet in infix_ops {
			if p.cur_tok.kind == parselet.token {
				left = parselet.parse(mut p, left) or { return err }
				break
			}
		}
	}

	return left
}

pub fn (p &Parser) get_precedence() Precedence {
	for parselet in infix_ops {
		if p.peek(parselet.token) {
			return parselet.prec
		}
	}
	return .none
}

pub fn (mut p Parser) parse_program() ![]INode {
	mut nodes := []INode{}
	for !p.done {
		nodes << p.parse_statement() or {
			return err
		}
	}
	return nodes
}
