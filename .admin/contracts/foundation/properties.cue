@experiment(functions)

package foundation

#ContractProperty: close({
	id:               #PropertyID
	description:      #NonEmptyLine
	targetDefinition: #NonEmptyLine
	preconditions:    [...#NonEmptyLine] & [_, ...]
	mutationClass:    #NonEmptyLine
	preservedTerms:   [...#NonEmptyLine] & [_, ...]
	changedTerms:     [...#NonEmptyLine] & [_, ...]
	expectedResult:   "reject"
	rejectionCode:    #PropertyID
	negativeFixture:  #NonEmptyLine
})

#ContractPropertyCatalog: close({
	schema: #NonEmptyLine
	properties: [#PropertyID]~(ID,_): #ContractProperty & {id: ID}
})
