%{
/* lexer.l - SysY词法分析器 (与Bison配合使用) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "syntax.h"
#include "syntax.tab.h"

/* 外部变量声明 */
extern int error_count;

/* 辅助函数声明 */
int convert_octal(char *str);
int convert_hex(char *str);
double convert_float(char *str);
%}

/* Flex选项 */
%option noyywrap
%option yylineno
%option nounput
%option noinput

/* 正则表达式定义 */
digit       [0-9]
hexdigit    [0-9a-fA-F]
letter      [_a-zA-Z]
id          {letter}({letter}|{digit})*

/* 浮点数部分 */
exponent    [eE][+-]?{digit}+
hex_exp     [pP][+-]?{digit}+

/* 十进制浮点数 */
float_dec1  {digit}+\.{digit}*{exponent}?
float_dec2  {digit}*\.{digit}+{exponent}?
float_dec3  {digit}+{exponent}

/* 十六进制浮点数 */
float_hex   0[xX]{hexdigit}+\.?{hexdigit}*{hex_exp}|0[xX]{hexdigit}*\.{hexdigit}+{hex_exp}

/* 注释 */
line_comment    "//"[^\n]*
block_comment   "/"\*([^*]|\*+[^*/])*\*+"/"

/* 空白符 */
whitespace  [ \t\r\f]
newline     \n

%%
    /* 规则部分 */

    /* 1. 注释和空白符 */
{line_comment}  { /* 跳过单行注释 */ }
{block_comment} { /* 跳过块注释 */ }
{whitespace}+   { /* 跳过空白符 */ }
{newline}       { /* 跳过换行 */ }

    /* 2. 关键字 */
"int"       { yylval.node = create_token_node("INTTK", yylineno, "int"); return INTTK; }
"float"     { yylval.node = create_token_node("FLOATTK", yylineno, "float"); return FLOATTK; }
"void"      { yylval.node = create_token_node("VOIDTK", yylineno, "void"); return VOIDTK; }
"const"     { yylval.node = create_token_node("CONSTTK", yylineno, NULL); return CONSTTK; }
"if"        { yylval.node = create_token_node("IFTK", yylineno, NULL); return IFTK; }
"else"      { yylval.node = create_token_node("ELSETK", yylineno, NULL); return ELSETK; }
"while"     { yylval.node = create_token_node("WHILETK", yylineno, NULL); return WHILETK; }
"break"     { yylval.node = create_token_node("BREAKTK", yylineno, NULL); return BREAKTK; }
"continue"  { yylval.node = create_token_node("CONTINUETK", yylineno, NULL); return CONTINUETK; }
"return"    { yylval.node = create_token_node("RETURNTK", yylineno, NULL); return RETURNTK; }

    /* 3. 浮点数常量 - 必须在整数之前匹配 */
    /* 十进制浮点数 */
{float_dec1}|{float_dec2}|{float_dec3} {
    char buffer[64];
    sprintf(buffer, "%g", atof(yytext));
    yylval.node = create_token_node("FLOATCON", yylineno, buffer);
    return FLOATCON;
}

    /* 十六进制浮点数 */
{float_hex} {
    char buffer[64];
    double value = strtod(yytext, NULL);
    sprintf(buffer, "%g", value);
    yylval.node = create_token_node("FLOATCON", yylineno, buffer);
    return FLOATCON;
}

    /* 4. 整数常量处理 */
    /* 4.1 匹配所有以0开头的数字和字母组合（包括错误情况） */
0[0-9A-Za-z]+ {
    char *text = yytext;
    int len = strlen(text);
    
    /* 检查是否为十六进制 */
    if(len >= 2 && text[0] == '0' && (text[1] == 'x' || text[1] == 'X')) {
        /* 检查是否包含非法十六进制字符 */
        int has_illegal = 0;
        for(int i = 2; i < len; i++) {
            if(!isxdigit(text[i])) {
                has_illegal = 1;
                break;
            }
        }
        if(has_illegal) {
            printf("Error type A at Line %d: Illegal hexadecimal number \"%s\"\n", 
                   yylineno, text);
            error_count++;
            yylval.node = create_token_node("INTCON", yylineno, "0");
            return INTCON;
        } else {
            /* 合法十六进制 */
            int value = convert_hex(text);
            char buffer[32];
            sprintf(buffer, "%d", value);
            yylval.node = create_token_node("INTCON", yylineno, buffer);
            return INTCON;
        }
    }
    /* 检查是否为八进制（以0开头，但不是十六进制） */
    else if(len >= 1 && text[0] == '0') {
        int all_digits = 1;
        int has_illegal = 0;
        for(int i = 1; i < len; i++) {
            if(!isdigit(text[i])) {
                all_digits = 0;
                break;
            }
            if(text[i] == '8' || text[i] == '9') {
                has_illegal = 1;
            }
        }
        if(all_digits && has_illegal) {
            printf("Error type A at Line %d: Illegal octal number \"%s\"\n", 
                   yylineno, text);
            error_count++;
            yylval.node = create_token_node("INTCON", yylineno, "0");
            return INTCON;
        } else if(all_digits) {
            /* 合法八进制 */
            int value = convert_octal(text);
            char buffer[32];
            sprintf(buffer, "%d", value);
            yylval.node = create_token_node("INTCON", yylineno, buffer);
            return INTCON;
        }
    }
    /* 其他情况作为普通整数处理 */
    yylval.node = create_token_node("INTCON", yylineno, "0");
    return INTCON;
}

    /* 4.2 单独的0 */
0 {
    yylval.node = create_token_node("INTCON", yylineno, "0");
    return INTCON;
}

    /* 4.3 十进制数（1-9开头） */
[1-9][0-9]* {
    yylval.node = create_token_node("INTCON", yylineno, yytext);
    return INTCON;
}

    /* 5. 标识符 */
{id} {
    yylval.node = create_token_node("ID", yylineno, yytext);
    return ID;
}

    /* 6. 运算符 */
"=="    { yylval.node = create_token_node("EQL", yylineno, NULL); return EQL; }
"!="    { yylval.node = create_token_node("NEQ", yylineno, NULL); return NEQ; }
"<="    { yylval.node = create_token_node("LEQ", yylineno, NULL); return LEQ; }
">="    { yylval.node = create_token_node("GEQ", yylineno, NULL); return GEQ; }
"&&"    { yylval.node = create_token_node("AND", yylineno, NULL); return AND; }
"||"    { yylval.node = create_token_node("OR", yylineno, NULL); return OR; }
"<"     { yylval.node = create_token_node("LSS", yylineno, NULL); return LSS; }
">"     { yylval.node = create_token_node("GRE", yylineno, NULL); return GRE; }
"!"     { yylval.node = create_token_node("NOT", yylineno, NULL); return NOT; }
"+"     { yylval.node = create_token_node("PLUS", yylineno, NULL); return PLUS; }
"-"     { yylval.node = create_token_node("MINU", yylineno, NULL); return MINU; }
"*"     { yylval.node = create_token_node("MULT", yylineno, NULL); return MULT; }
"/"     { yylval.node = create_token_node("DIV", yylineno, NULL); return DIV; }
"%"     { yylval.node = create_token_node("MOD", yylineno, NULL); return MOD; }

    /* 7. 赋值运算符 */
"="     { yylval.node = create_token_node("ASSIGN", yylineno, NULL); return ASSIGN; }

    /* 8. 分隔符 */
","     { yylval.node = create_token_node("COMMA", yylineno, NULL); return COMMA; }
";"     { yylval.node = create_token_node("SEMICN", yylineno, NULL); return SEMICN; }
"("     { yylval.node = create_token_node("LPARENT", yylineno, NULL); return LPARENT; }
")"     { yylval.node = create_token_node("RPARENT", yylineno, NULL); return RPARENT; }
"{"     { yylval.node = create_token_node("LBRACE", yylineno, NULL); return LBRACE; }
"}"     { yylval.node = create_token_node("RBRACE", yylineno, NULL); return RBRACE; }
"["     { yylval.node = create_token_node("LBRACK", yylineno, NULL); return LBRACK; }
"]"     { yylval.node = create_token_node("RBRACK", yylineno, NULL); return RBRACK; }

    /* 9. 非法字符 */
. {
    printf("Error type A at Line %d: Invalid character \"%c\"\n", 
           yylineno, yytext[0]);
    error_count++;
}

%%
