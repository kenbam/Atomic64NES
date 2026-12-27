// Test ROM: does the RSP get its sound entries the way the NES core expects? One result page, then the game.
#include <stdint.h>
typedef uint32_t u32; typedef uint16_t u16; typedef uint8_t u8;
#define REG(a) (*(volatile u32*)(a))
#define SP(n) REG(0xa4040000+(n)*4)
#define SP_PC REG(0xa4080000)
#define DMEM(n) REG(0xa4000000+(n)*4)
#define IMEM(n) REG(0xa4001000+(n)*4)
#define COUNT ({u32 c; asm volatile("mfc0 %0,$9":"=r"(c)); c;})
#define PER_MS 46875
#ifndef FAULT
#define FAULT 0
#endif
extern const u8 font[2048];
extern u32 _rsp[]; extern char rsp_dma[],rsp_queue[],rsp_take[],rsp_mem[],rsp_long[];
#define PC(f) ((u32)(f)-(u32)_rsp)
#define FB ((volatile u16*)0xa0340000)
static int cx,cy;
static void put(char c){
  if(c=='\n'){cx=0;cy++;return;}
  const u8*g=font+8*(u8)c;
  for(int y=0;y<8;y++)for(int x=0;x<8;x++)FB[(28+cy*10+y)*320+32+cx*8+x]=(g[y]>>(7-x))&1?0xffff:1;
  cx++;
}
static void s(const char*t){while(*t)put(*t++);}
static void hex(u32 v,int n){while(n--)put("0123456789abcdef"[(v>>(n*4))&15]);}
static void dec(u32 v){char b[11];int i=10;b[10]=0;do b[--i]='0'+v%10;while(v/=10);s(b+i);}
static void ms(u32 n){u32 t=COUNT;while(COUNT-t<n*PER_MS);}

static void video(void){
  for(int i=0;i<320*240;i++)FB[i]=1;
  static const u32 v[14]={0x3202,0x340000,320,2,0,0x3e52239,525,0xc15,0xc150c15,0x6c02ec,0x2501ff,0xe0204,0x200,0x400};
  for(int i=0;i<14;i++)REG(0xa4400000+i*4)=v[i];
}

// 0 when the RSP has stopped, 1 when the time is over. what: 0 waits quietly, 1 reads RDRAM, 2 reads DMEM, all as fast as possible
static int run(u32 pc,int load,u32 limit){
  SP(4)=2; while(!(SP(4)&1)); while(SP(6));
  SP_PC=pc; SP(4)=1|4|8|0x20|0x80;
  u32 t=COUNT; volatile u32*r=(volatile u32*)0xa0010000; volatile u32*d=(volatile u32*)0xa4000fc0;
  for(;;){
    if(load==1)for(int i=0;i<64;i++)(void)r[i*8];
    if(load==2)for(int i=0;i<64;i++)(void)d[i&15];
    if(SP(4)&1)return 0;
    if(COUNT-t>limit*PER_MS){SP(4)=2;ms(1);return 1;}
  }
}
static void params(void){for(int i=0;i<0x400;i++)DMEM(i)=0;}
static void line(int n,const char*t){cx=0;put('0'+n/10);put('0'+n%10);put(' ');s(t);cx=18;}
static void verdict(int bad,int late){cx=31;s(late?"TIME":bad?"BAD":"ok");put('\n');}

#define TABLE 0xa0100000
static void table(u32 size){
  for(u32 i=0;i<16;i++)for(u32 o=0;o<size;o+=4)REG(TABLE+i*size+o)=0xa5000000|i<<16|o;
}
static void dma(int n,const char*t,int method,u32 size,int load,u32 rounds){
  line(n,t);table(size);params();
  DMEM(0)=rounds;DMEM(1)=TABLE&0xffffff;DMEM(2)=method;DMEM(3)=size;DMEM(4)=FAULT==1&&method==0;
  int late=run(PC(rsp_dma),load,9000);
  dec(DMEM(8));put(' ');dec(DMEM(10));put(' ');dec(DMEM(9));
  verdict(DMEM(8),late);
}
static void queue(int n){
  line(n,"QUEUED DMA");table(32);params();
  DMEM(0)=50000;DMEM(1)=TABLE&0xffffff;DMEM(4)=FAULT==2;
  int late=run(PC(rsp_queue),0,9000);
  dec(DMEM(8));put(' ');dec(DMEM(9));put(' ');dec(DMEM(10));
  verdict(DMEM(8)||DMEM(9),late);
}

// The CPU hands over entries like the sound code of the core: create the line, fill it, write it back, then the number.
#define RING 0x80120000
#define CREATE(a) asm volatile(".set push\n.set mips3\ncache 0x0d,0(%0)\n.set pop"::"r"(a):"memory")
#define BACK(a) asm volatile(".set push\n.set mips3\ncache 0x19,0(%0)\n.set pop"::"r"(a):"memory")
#define DROP(a) asm volatile(".set push\n.set mips3\ncache 0x11,0(%0)\n.set pop"::"r"(a):"memory")
static void fill(volatile u32*p,u32 i){for(int k=0;k<8;k++)p[k]=i;}
static void take(int n,const char*t,int how,u32 rounds){
  line(n,t);params();
  for(int k=0;k<128;k++)REG((RING|0x20000000)+k*4)=0;
  DMEM(0)=RING&0xffffff;DMEM(7)=how==2?0:300;
  SP(4)=2;while(!(SP(4)&1));SP_PC=PC(rsp_take);
  u32 slow=0,most=0;int late=0;
  for(u32 i=1;i<=rounds;i++){
    volatile u32*p=(volatile u32*)(RING+(i&15)*32);
    int f=FAULT==3&&!(i&1023);
    if(f)DMEM(5)=i;
    if(f){if(SP(4)&1)SP(4)=1|4|8|0x80;ms(1);}
    if(how==1){fill((volatile u32*)((u32)p|0x20000000),i);}
    else{CREATE(p);CREATE((u32)p+16);fill(p,i);BACK(p);BACK((u32)p+16);}
    DMEM(5)=i;
    u32 t0=COUNT;
    while(DMEM(6)!=i){
      if(SP(4)&1){SP_PC=PC(rsp_take);SP(4)=1|4|8|0x80;}
      if(COUNT-t0>200*PER_MS){late=1;break;}
    }
    u32 d=COUNT-t0;if(d>most)most=d;
    if(late)break;
  }
  (void)slow;
  SP(4)=2;while(!(SP(4)&1));
  dec(DMEM(8));put(' ');dec(DMEM(12));put(' ');dec(DMEM(10));put('/');dec(DMEM(11));
  verdict(DMEM(8),late);
}

// Only the CPU: is the line in RDRAM as soon as the write-back is done?
static void back(int n,const char*t,int create){
  line(n,t);u32 bad=0,most=0,never=0;
  for(u32 i=1;i<=100000;i++){
    volatile u32*p=(volatile u32*)(RING+0x1000+(i&15)*16);volatile u32*q=(volatile u32*)((u32)p|0x20000000);
    if(create)CREATE(p);
    for(int k=0;k<4;k++)p[k]=i;
    if(!(FAULT==4&&!(i&1023)))BACK(p);
    if(q[0]!=i||q[3]!=i){
      bad++;u32 w=0;while((q[0]!=i||q[3]!=i)&&++w<20000);
      if(w>=20000)never++;
      if(w>most)most=w;
    }
  }
  dec(bad);put(' ');dec(most);put('/');dec(never);verdict(bad,0);
}

static void mem(int n){
  line(n,"SHARED DMEM");params();u32 bad=0,i=0;
  DMEM(0)=400000;DMEM(4)=FAULT==5;
  SP(4)=2;while(!(SP(4)&1));SP_PC=PC(rsp_mem);SP(4)=1|4|8|0x80;
  u32 t=COUNT;int late=0;
  do{i++;DMEM(0x100+(i&31))=i*0x10001;if(DMEM(0x100+(i&31))!=i*0x10001)bad++;
    if(COUNT-t>5000*PER_MS){late=1;SP(4)=2;break;}
  }while(!(SP(4)&1));
  dec(DMEM(8));put(' ');dec(bad);verdict(DMEM(8)||bad,late);
}

// Last: a DMA of length -1 with the start address of the sound output. It writes at most 2 MB, all of it inside the first 4.
#define LONG 0xa0080000
#define LONG_END 0xa0300000
static void longdma(int n){
  line(n,"LENGTH -1");
  for(u32 a=LONG;a<LONG_END;a+=4)REG(a)=0x5a5a5a5a;
  params();DMEM(0)=LONG&0xffffff;
  for(int i=0x40;i<0x400;i++)DMEM(i)=0xd0000000|i;
  u32 code[3]={0xc0de0001,0xc0de0002,0xc0de0003};for(int i=0;i<3;i++)IMEM(0x3f0+i)=code[i];
  int late=run(PC(rsp_long),0,3000);
  if(FAULT==6){REG(LONG+0x40000)=code[0];}
  u32 words=0,last=0,seen=0;
  for(u32 a=LONG;a<LONG_END;a+=4){u32 v=REG(a);if(v!=0x5a5a5a5a){words++;last=a-LONG+4;}if(v>>16==0xc0de&&v<0xc0de0004)seen++;}
  dec(words*4);s("B TO ");hex(last,6);put('\n');
  cx=3;s("PROGRAM CODE IN RDRAM ");dec(seen);verdict(seen,late);
}

static u32 pad(void){
  static u32 b[16] __attribute__((aligned(16)));volatile u32*u=(volatile u32*)((u32)b|0x20000000);
  DROP(b);DROP((u32)b+16);DROP((u32)b+32);DROP((u32)b+48);
  for(int i=0;i<16;i++)u[i]=0;
  u[0]=0xff010401;u[1]=0xffffffff;u[2]=0xfe000000;u[15]=1;
  u32 t=COUNT;
  while(REG(0xa4800018)&3)if(COUNT-t>50*PER_MS)return 0;
  REG(0xa4800000)=(u32)b&0xffffff;REG(0xa4800010)=0x1fc007c0;
  while(REG(0xa4800018)&3)if(COUNT-t>50*PER_MS)return 0;
  REG(0xa4800000)=(u32)b&0xffffff;REG(0xa4800004)=0x1fc007c0;
  while(REG(0xa4800018)&3)if(COUNT-t>50*PER_MS)return 0;
  return (u[0]>>8&0xc0)?0:u[1]>>16;
}

void main(void){
  REG(0xa430000c)=0x555;video();
  s("NES TEST 18  ");s(COMMIT);if(FAULT){s(" FAULT ");dec(FAULT);}put('\n');
  // the RSP programs
  SP(4)=0xaaaaae;while(!(SP(4)&1));while(SP(6));
  for(int i=0;i<0x400;i++)IMEM(i)=_rsp[i];
  u32 dp=REG(0xa410000c),mi=REG(0xa4300004);
  dma( 1,"DMA, BUSY",0,32,0,100000);
  dma( 2," CPU ON RDRAM",0,32,1,100000);
  dma( 3," CPU ON DMEM",0,32,2,100000);
  dma( 4," 1072 BYTES",0,0x430,1,20000);
  dma( 5,"STATUS BITS",1,32,1,100000);
  dma( 6,"LENGTH REG",2,32,1,100000);
  queue(7);
  take(8,"ENTRY, RUN",0,100000);
  take(9,"ENTRY, START",2,100000);
  take(10," UNCACHED",1,100000);
  back(11,"WRITE BACK",1);
  back(12," NO CREATE",0);
  mem(13);
  longdma(14);
  s("DP ");hex(dp,3);s(" MI ");hex(mi,2);s("\n\nPHOTO, THEN PRESS A FOR THWAITE");
  while(pad()&0x8000);
  while(!(pad()&0x8000))ms(20);
  // back to the start of the core
  SP(4)=2;REG(0xa4400000)=0;ms(40);
  REG(0xa0000300+0x5c)=0x4e455354;
  while(REG(0xa4600010)&3);
  REG(0xa4600000)=0x400;REG(0xa4600004)=0x10001000;REG(0xa460000c)=0xfffff;
  while(REG(0xa4600010)&3);
  for(u32 a=0x80000000;a<0x80002000;a+=16)asm volatile(".set push\n.set mips3\ncache 1,0(%0)\n.set pop"::"r"(a));
  for(u32 a=0x80000000;a<0x80004000;a+=32)asm volatile(".set push\n.set mips3\ncache 0,0(%0)\n.set pop"::"r"(a));
  ((void(*)(void))0x80000400)();
}
