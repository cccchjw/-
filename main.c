#include <stdio.h>
#include <stdlib.h>

/* 声明外部变量 */
extern FILE *yyin;
extern int yylex(void);
extern int error_count;

int main(int argc, char **argv) {
    if(argc < 2) {
        fprintf(stderr, "Usage: %s <input_file.sy>\n", argv[0]);
        return 1;
    }
    
    /* 打开输入文件 */
    FILE *input_file = fopen(argv[1], "r");
    if(!input_file) {
        fprintf(stderr, "Error: Cannot open file %s\n", argv[1]);
        return 1;
    }
    
    /* 设置输入文件 */
    yyin = input_file;
    
    /* 初始化错误计数器 */
    error_count = 0;
    
    /* 开始词法分析 */
    yylex();
    
    /* 关闭文件 */
    fclose(input_file);
    
    /* 如果有错误，返回非零值 */
    if(error_count > 0) {
        fprintf(stderr, "Lexical analysis completed with %d error(s)\n", error_count);
        return 1;
    }
    
    return 0;
}