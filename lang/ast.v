module lang

pub interface INode {}

pub struct NodeNone {}

// Statements

pub struct NodeStatExpr implements INode {
pub:
	expr INode
}

pub struct NodeStatWhile implements INode {
pub:
	cond INode
	expr INode
}

pub struct NodeStatReturn implements INode {
pub:
	expr INode
}

pub struct NodeString implements INode {
pub:
	value string
}

// Literals

pub struct NodeNumber implements INode {
pub:
	value f64
}

pub struct NodeBool implements INode {
pub:
	value bool
}

pub struct NodeNull implements INode {
}

pub struct NodeIdent implements INode {
pub:
	name string
}

pub struct NodeList implements INode {
pub:
	entries []INode
}

pub struct NodeMap implements INode {
pub:
	entries map[string]INode
}

// Expressions

pub struct NodeGroup implements INode {
pub:
	value INode
}

pub struct NodeBlock implements INode {
pub:
	code []INode
}

pub struct NodeFunc implements INode {
pub:
	params []string
	code   INode
}

pub struct NodeMacro implements INode {
pub:
	param ?string
	code  INode
}

pub struct NodeIf implements INode {
pub:
	cond       INode
	true_expr  INode
	false_expr ?INode
}

pub struct NodeLet implements INode {
pub:
	name string
	expr INode
}

pub struct NodeCall implements INode {
pub:
	left   INode
	params []INode
}

pub struct NodeBinaryOp implements INode {
pub:
	kind  OperatorKind
	left  INode
	right INode
}

pub struct NodeUnaryOp implements INode {
pub:
	kind OperatorKind
	expr INode
}
