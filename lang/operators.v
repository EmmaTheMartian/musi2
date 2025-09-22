module lang

pub enum OperatorKind {
	// binary operators
	add  // +
	sub  // -
	mul  // *
	div  // /
	mod  // %
	eq   // ==
	neq  // !=
	gt   // >
	lt   // <
	gteq // >=
	lteq // <=
	and  // and
	@or  // or
	dot  // .

	let    // let
	assign // =
	index  // x[y]
	call   // x(y)
	pipe   // ->

	conditional // if/else

	// unary operators
	group  // (a)
	block  // do a end
	negate // -
	not    // not

	// primary expressions
	string
	number
	true
	false
	null
	ident
	list
	map
	function
	macro
}

pub enum Precedence {
	none
	assign      // let =
	conditional // if/else
	logical_or  // or
	logical_and // and
	equality    // == !=
	comparison  // > < >= <=
	term        // + -
	product     // * / %
	unary       // not -
	call        // . () []
	pipe        // ->
	primary
}

pub interface IPrefixParselet {
	token TokenKind
	kind  OperatorKind

	parse(mut Parser) !INode
}

pub struct LiteralParselet implements IPrefixParselet {
pub:
	token  TokenKind
	kind   OperatorKind
	mapper fn (mut Parser) !INode @[required]
}

pub fn (lp LiteralParselet) parse(mut p Parser) !INode {
	return lp.mapper(mut p)
}

fn literal_op(token TokenKind, kind OperatorKind, mapper fn (mut Parser) !INode) LiteralParselet {
	return LiteralParselet{token, kind, mapper}
}

pub struct ListParselet implements IPrefixParselet {
pub:
	token TokenKind    = .obracket
	kind  OperatorKind = .list
}

pub fn (parselet ListParselet) parse(mut p Parser) !INode {
	mut entries := []INode{}
	for !p.accept(.cbracket) {
		entries << p.parse_expression() or { return err }
		p.accept(.comma)
	}
	return NodeList{entries}
}

pub struct MapParselet implements IPrefixParselet {
pub:
	token TokenKind    = .obrace
	kind  OperatorKind = .map
}

pub fn (parselet MapParselet) parse(mut p Parser) !INode {
	mut entries := map[string]INode{}
	for !p.accept(.cbrace) {
		p.expect('map', .ident) or { return err }
		name := p.cur_tok.get_text(p.lexer)
		p.expect('map', .op_assign) or { return err }
		value := p.parse_expression() or { return err }
		entries[name] = value
		p.accept(.comma)
	}
	return NodeMap{entries}
}

pub struct UnaryParselet implements IPrefixParselet {
pub:
	token TokenKind
	kind  OperatorKind
}

pub fn (up UnaryParselet) parse(mut p Parser) !INode {
	node := p.parse_expression() or { return err }
	return NodeUnaryOp{
		kind: up.kind
		expr: node
	}
}

pub struct GroupParselet implements IPrefixParselet {
pub:
	token TokenKind    = .oparen
	kind  OperatorKind = .group
}

pub fn (parselet GroupParselet) parse(mut p Parser) !INode {
	node := p.parse_expression() or { return err }
	p.expect('group', .cparen) or { return err }
	return NodeGroup{node}
}

pub struct CodeBlockParselet implements IPrefixParselet {
pub:
	token TokenKind    = .kw_do
	kind  OperatorKind = .block
}

pub fn (parselet CodeBlockParselet) parse(mut p Parser) !INode {
	start_tok := p.cur_tok

	mut code := []INode{}

	for {
		if p.accept(.kw_end) {
			break
		} else if p.done {
			return error('unexpected eof in code block at ${p.lexer.file}:${start_tok.line}:${start_tok.col}')
		}

		code << p.parse_statement() or { return err }
	}

	return NodeBlock{
		code: code
	}
}

pub struct LetParselet implements IPrefixParselet {
pub:
	token TokenKind    = .kw_let
	kind  OperatorKind = .let
}

pub fn (parselet LetParselet) parse(mut p Parser) !INode {
	p.expect('let', .ident) or { return err }
	name := p.cur_tok.get_text(p.lexer)
	p.expect('let', .op_assign) or { return err }
	expr := p.parse_expression() or { return err }
	return NodeLet{name, expr}
}

pub struct FnParselet implements IPrefixParselet {
pub:
	token TokenKind    = .kw_fn
	kind  OperatorKind = .function
}

pub fn (parselet FnParselet) parse(mut p Parser) !INode {
	mut params := []string{}
	for !p.peek(.kw_do) {
		p.expect('fn parameters', .ident) or { return err }
		params << p.cur_tok.get_text(p.lexer)
		p.accept(.comma)
	}

	expr := p.parse_expression() or { return err }
	if expr !is NodeBlock {
		return error('fn requires a do/end block')
	}

	return NodeFunc{params, expr}
}

pub struct MacroParselet implements IPrefixParselet {
pub:
	token TokenKind    = .kw_macro
	kind  OperatorKind = .function
}

pub fn (parselet MacroParselet) parse(mut p Parser) !INode {
	mut params := []string{}
	for !p.peek(.kw_do) {
		p.expect('macro parameters', .ident) or { return err }
		params << p.cur_tok.get_text(p.lexer)
		p.accept(.comma)
	}
	if params.len > 1 {
		return error('macros can only have up to 1 parameter.')
	}

	expr := p.parse_expression() or { return err }
	if expr !is NodeBlock {
		return error('macro requires a do/end block')
	}

	return NodeMacro{params[0] or { none }, expr}
}

pub struct IfParselet implements IPrefixParselet {
pub:
	token TokenKind   = .kw_if
	kind OperatorKind = .conditional
}

pub fn (parselet IfParselet) parse(mut p Parser) !INode {
	cond := p.parse_expression() or { return err }
	p.expect('if', .kw_do) or { return err }

	mut true_code := []INode{}
	mut parse_else := false
	for {
		true_code << p.parse_statement() or { return err }
		if p.accept(.kw_end) {
			break
		} else if p.accept(.kw_else) {
			parse_else = true
			break
		} else if p.done {
			return error(p.err_unexpected_eof('if', p.cur_tok))
		}
	}
	true_block := NodeBlock{true_code}

	mut false_block := ?INode(none)
	if parse_else {
		if p.accept(.kw_if) {
			false_block = parselet.parse(mut p) or { return err }
		} else {
			mut false_code := []INode{}
			for !p.accept(.kw_end) {
				false_code << p.parse_statement() or { return err }
				if p.done {
					return error(p.err_unexpected_eof('else', p.cur_tok))
				}
			}
			false_block = NodeBlock{false_code}
		}
	}

	return NodeIf{cond, true_block, false_block}
}

pub const prefix_ops = [
	IPrefixParselet(literal_op(.string, .string, |p| NodeString{ value: p.cur_tok.get_text(p.lexer) })),
	literal_op(.number, .number, |p| NodeNumber{ value: p.cur_tok.get_text(p.lexer).f64() }),
	literal_op(.true, .true, |p| NodeBool{ value: true }),
	literal_op(.false, .false, |p| NodeBool{ value: false }),
	literal_op(.null, .null, |p| NodeNull{}),
	literal_op(.ident, .ident, |p| NodeIdent{ name: p.cur_tok.get_text(p.lexer) }),
	ListParselet{},
	MapParselet{},
	UnaryParselet{.kw_not, .not},
	UnaryParselet{.op_sub, .negate},
	GroupParselet{},
	CodeBlockParselet{},
	LetParselet{},
	FnParselet{},
	MacroParselet{},
	IfParselet{},
]

pub interface IInfixParselet {
	token TokenKind
	kind  OperatorKind
	prec  Precedence

	parse(mut Parser, INode) !INode
}

pub struct BinaryOpParselet implements IInfixParselet {
pub:
	token    TokenKind
	kind     OperatorKind
	prec     Precedence
	is_right bool
}

pub fn (parselet BinaryOpParselet) parse(mut p Parser, left INode) !INode {
	prec := unsafe { Precedence(int(parselet.prec) - if parselet.is_right { 1 } else { 0 }) }
	right := p.parse_expression(prec: prec) or { return err }
	return NodeBinaryOp{parselet.kind, left, right}
}

pub struct CallParselet implements IInfixParselet {
pub:
	token TokenKind    = .oparen
	kind  OperatorKind = .call
	prec  Precedence   = .call
}

pub fn (parselet CallParselet) parse(mut p Parser, left INode) !INode {
	if p.accept(.cparen) {
		return NodeCall{left, []}
	}

	mut exprs := []INode{}
	for {
		if p.done {
			return p.err_unexpected_token('parameter list')
		}

		exprs << p.parse_expression() or { return err }
		if p.accept(.cparen) {
			break
		}
		p.expect('parameter list', .comma) or { return err }
	}

	return NodeCall{left, exprs}
}

pub const infix_ops = [
	IInfixParselet(BinaryOpParselet{.op_add, .add, .term, false}),
	BinaryOpParselet{.op_sub, .sub, .term, false},
	BinaryOpParselet{.op_mul, .mul, .product, false},
	BinaryOpParselet{.op_div, .div, .product, false},
	BinaryOpParselet{.op_mod, .mod, .product, false},
	BinaryOpParselet{.op_eq, .eq, .equality, false},
	BinaryOpParselet{.op_neq, .neq, .equality, false},
	BinaryOpParselet{.op_gt, .gt, .comparison, false},
	BinaryOpParselet{.op_lt, .lt, .comparison, false},
	BinaryOpParselet{.op_gteq, .gteq, .comparison, false},
	BinaryOpParselet{.op_lteq, .lteq, .comparison, false},
	BinaryOpParselet{.kw_and, .and, .logical_and, false},
	BinaryOpParselet{.kw_or, .@or, .logical_or, false},
	BinaryOpParselet{.op_assign, .assign, .assign, false},
	BinaryOpParselet{.op_dot, .dot, .primary, false},
	BinaryOpParselet{.op_pipe, .pipe, .pipe, false},
	CallParselet{},
]
