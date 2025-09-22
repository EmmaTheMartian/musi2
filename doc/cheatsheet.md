# cheatsheet

> based on <https://devhints.io/lua>

```musi
# comments
# multiline comments do not exist

# literals
'string'
"string"
'strings can
be multiline'
123
1.23
true
false
null

# variables
# initialization requires the `let` keyword
let name = 'Gandalf'
# reassignment does not use the keyword
name = 'Frodo'

# conditionals
if name == 'Gandalf' then
	println('Hello, Gandalf!')
else if name == 'Frodo' then
	println('Hello, Frodo!')
else
	fprintln('Hello, %!', [name])
end

# functions
# Functions are first-class, and they must be assigned to a
# variable if you want to reuse them.
let greet = fn greeting, user do
	fprintln('%, %!', [greeting, user])
end

let return_something = fn do
	# Note that `return` cannot return nothing. It
	# needs a value after it.
	# If you want to return nothing, use `return null`
	return 'something'
end

# lists
let names = ['Gandalf', 'Frodo'] # trailing commas are allowed
lists.append(names, 'Bilbo')
println(lists[0])

# tables
let names_and_ages = {
	gandalf = 50000,
	frodo = 50,
}
# no `let` needed with tables
names_and_ages.bilbo = 111

# loops
let i = 0
while i > 10 do
	println('Bozo!')
	i = i + 1
end

lists.each(names, fn it do
	println(it)
end)

tables.pairs(names, fn pair do
	fprintln('%=%', [it.key, it.value])
end)
```
