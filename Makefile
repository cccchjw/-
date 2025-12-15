# Makefile for SysY Lexer and Parser

CC = gcc
FLEX = flex
BISON = bison
CFLAGS = -std=c11 -Wall

# 目标
LEXER = lexer
PARSER = parser

all: $(LEXER) $(PARSER)

# 独立词法分析器 (任务4.2)
$(LEXER): lex_standalone.yy.c
	$(CC) $(CFLAGS) -o $@ $<

lex_standalone.yy.c: lexer_standalone.l
	$(FLEX) -o $@ $<

# 语法分析器 (任务4.3)
$(PARSER): lex.yy.c syntax.tab.c syntax.tab.h syntax.h
	$(CC) $(CFLAGS) -o $@ lex.yy.c syntax.tab.c

syntax.tab.c syntax.tab.h: syntax.y syntax.h
	$(BISON) -d syntax.y

lex.yy.c: lexer.l syntax.tab.h syntax.h
	$(FLEX) lexer.l

clean:
	rm -f $(LEXER) $(LEXER).exe $(PARSER) $(PARSER).exe
	rm -f lex.yy.c lex_standalone.yy.c syntax.tab.c syntax.tab.h *.o

test-lexer: $(LEXER)
	@echo "=== Testing lexer with case_4_2_1.sy ==="
	./$(LEXER) case_4_2_1.sy
	@echo ""
	@echo "=== Testing lexer with case_4_2_3_err.sy ==="
	./$(LEXER) case_4_2_3_err.sy

test-parser: $(PARSER)
	@echo "=== Testing parser with case_4_2_3.sy ==="
	./$(PARSER) case_4_2_3.sy

.PHONY: all clean test-lexer test-parser
