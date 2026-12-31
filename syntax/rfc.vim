if exists('b:current_syntax')
  finish
endif

syntax case match
syntax match rfcHeading /^\%(\d\+\%(\.\d\+\)*\.\?\|Appendix [A-Z]\.\?\|[A-Z]\%(\.\d\+\)\+\.\?\)\s\+.*$/ contains=rfcReference,rfcKeyword,rfcNegative
syntax match rfcFront /^\%(Abstract\|Table of Contents\|Copyright Notice\|Status of [tT]his Memo\|Acknowledg[e]\?ments\|Authors\=' Addresses\)$/
syntax match rfcPage /^.*\[Page \d\+\]\s*$/
syntax match rfcPage /^RFC\s\+\d\+\s\{2,}.*$/
syntax match rfcPage /\%x0c/
syntax match rfcSection /\c\<\%(Section\|Appendix\)\s\+[A-Z0-9]\+\%(\.\d\+\)*\>/
syntax match rfcReference /\c\[\?\<RFC\s*#\?\s*\d\+\>\]\?/
syntax match rfcUrl /https\?:\/\/[^ <>"]\+/
syntax match rfcKeyword /\<\%(MUST\|SHOULD\|MAY\|SHALL\|REQUIRED\|RECOMMENDED\|OPTIONAL\)\>/
syntax match rfcNegative /\<\%(\%(MUST\|SHALL\|SHOULD\)\s\+NOT\|NOT\s\+RECOMMENDED\)\>/
highlight default link rfcHeading Title
highlight default link rfcFront Title
highlight default link rfcPage Comment
highlight default link rfcReference Underlined
highlight default link rfcSection Identifier
highlight default link rfcKeyword Keyword
highlight default link rfcNegative WarningMsg
highlight default link rfcUrl Underlined
let b:current_syntax = 'rfc'
