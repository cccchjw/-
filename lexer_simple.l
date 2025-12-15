%{
/* lexer_standalone.l - SysY独立词法分析器 (任务4.2) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

/* 全局变量 */
int error_count = 0;

/* 存储词法单元的结构 */
typedef struct Token {
    char type[32];
    char value[256];
    struct Token *next;
} Token;

Token *token_list = NULL;
Token *token_tail = NULL;

/* 函数声明 */
int convert_octal(char *str);
int convert_hex(char *str);
void add_token(const char *type, const char *value);
void print_tokens(void);
void free_tokens(void);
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
"int"       { add_token("INTTK", "int"); }
"float"     { add_token("FLOATTK", "float"); }
"void"      { add_token("VOIDTK", "void"); }
"const"     { add_token("CONSTTK", "const"); }
"if"        { add_token("IFTK", "if"); }
"else"      { add_token("ELSETK", "else"); }
"while"     { add_token("WHILETK", "while"); }
"break"     { add_token("BREAKTK", "break"); }
"continue"  { add_token("CONTINUETK", "continue"); }
"return"    { add_token("RETURNTK", "return"); }

    /* 3. 浮点数常量 - 必须在整数之前匹配 */
{float_dec1}|{float_dec2}|{float_dec3} {
    char buffer[64];
    sprintf(buffer, "%g", atof(yytext));
    add_token("FLOATCON", buffer);
}

{float_hex} {
    char buffer[64];
    double value = strtod(yytext, NULL);
    sprintf(buffer, "%g", value);
    add_token("FLOATCON", buffer);
}

    /* 4. 整数常量处理 */
0[0-9A-Za-z]+ {
    char *text = yytext;
    int len = strlen(text);
    
    /* 检查是否为十六进制 */
    if(len >= 2 && text[0] == '0' && (text[1] == 'x' || text[1] == 'X')) {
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
        } else {
            int value = convert_hex(text);
            char buffer[32];
            sprintf(buffer, "%d", value);
            add_token("INTCON", buffer);
        }
    }
    /* 检查是否为八进制 */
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
        } else if(all_digits) {
            int value = convert_octal(text);
            char buffer[32];
            sprintf(buffer, "%d", value);
            add_token("INTCON", buffer);
        }
    }
}

0 { add_token("INTCON", "0"); }

[1-9][0-9]* { add_token("INTCON", yytext); }

    /* 5. 标识符 */
{id} { add_token("ID", yytext); }

    /* 6. 运算符 */
"=="    { add_token("EQL", "=="); }
"!="    { add_token("NEQ", "!="); }
"<="    { add_token("LEQ", "<="); }
">="    { add_token("GEQ", ">="); }
"&&"    { add_token("AND", "&&"); }
"||"    { add_token("OR", "||"); }
"<"     { add_token("LSS", "<"); }
">"     { add_token("GRE", ">"); }
"!"     { add_token("NOT", "!"); }
"+"     { add_token("PLUS", "+"); }
"-"     { add_token("MINU", "-"); }
"*"     { add_token("MULT", "*"); }
"/"     { add_token("DIV", "/"); }
"%"     { add_token("MOD", "%"); }

    /* 7. 赋值运算符 */
"="     { add_token("ASSIGN", "="); }

    /* 8. 分隔符 */
","     { add_token("COMMA", ","); }
";"     { add_token("SEMICN", ";"); }
"("     { add_token("LPARENT", "("); }
")"     { add_token("RPARENT", ")"); }
"{"     { add_token("LBRACE", "{"); }
"}"     { add_token("RBRACE", "}"); }
"["     { add_token("LBRACK", "["); }
"]"     { add_token("RBRACK", "]"); }

    /* 9. 非法字符 */
. {
    printf("Error type A at Line %d: Invalid character \"%c\"\n", 
           yylineno, yytext[0]);
    error_count++;
}

%%

/* 添加词法单元到列表 */
void add_token(const char *type, const char *value) {
    Token *t = (Token *)malloc(sizeof(Token));
    strcpy(t->type, type);
    strcpy(t->value, value);
    t->next = NULL;
    
    if (token_list == NULL) {
        token_list = t;
        token_tail = t;
    } else {
        token_tail->next = t;
        token_tail = t;
    }
}

/* 打印词法单元列表 */
void print_tokens(void) {
    Token *t = token_list;
    while (t != NULL) {
        printf("<%s, %s>\n", t->type, t->value);
        t = t->next;
    }
}

/* 释放词法单元列表 */
void free_tokens(void) {
    Token *t = token_list;
    while (t != NULL) {
        Token *next = t->next;
        free(t);
        t = next;
    }
    token_list = NULL;
    token_tail = NULL;
}

/* 八进制转十进制 */
int convert_octal(char *str) {
    int result = 0;
    int i = (str[0] == '0') ? 1 : 0;
    for (; str[i] != '\0'; i++) {
        result = result * 8 + (str[i] - '0');
    }
    return result;
}

/* 十六进制转十进制 */
int convert_hex(char *str) {
    int result = 0;
    int i = 2;
    for (; str[i] != '\0'; i++) {
        char c = str[i];
        if (c >= '0' && c <= '9') {
            result = result * 16 + (c - '0');
        } else if (c >= 'a' && c <= 'f') {
            result = result * 16 + (c - 'a' + 10);
        } else if (c >= 'A' && c <= 'F') {
            result = result * 16 + (c - 'A' + 10);
        }
    }
    return result;
}

/* 主函数 */
int main(int argc, char **argv) {
#ifdef _WIN32
    system("chcp 65001 > nul");
#endif

    if (argc > 1) {
        FILE *file = fopen(argv[1], "r");
        if (!file) {
            fprintf(stderr, "Error: Cannot open file %s\n", argv[1]);
            return 1;
        }
        yyin = file;
    }

    error_count = 0;
    yylex();

    /* 只有在没有错误时才输出词法单元 */
    if (error_count == 0) {
        print_tokens();
    }

    free_tokens();

    if (argc > 1) {
        fclose(yyin);
    }

    return error_count > 0 ? 1 : 0;
}
