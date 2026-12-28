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
static int cx,cy; static u8 page[25*40];
static void put(char c){
  if(c=='\n'){cx=0;cy++;return;}
  if(cy<25&&cx<40)page[cy*40+cx]=c;
  const u8*g=font+8*(u8)c;
  for(int y=0;y<8;y++)for(int x=0;x<8;x++)FB[(20+cy*9+y)*320+32+cx*8+x]=(g[y]>>(7-x))&1?0xffff:1;
  cx++;
}
static void s(const char*t){while(*t)put(*t++);}
static void hex(u32 v,int n){while(n--)put("0123456789abcdef"[(v>>(n*4))&15]);}
static void dec(u32 v){char b[11];int i=10;b[10]=0;do b[--i]='0'+v%10;while(v/=10);s(b+i);}
// Every wait has a limit, so that the page always comes. stuck counts the waits that reached it.
static u32 stuck;
#define WAIT(c) do{u32 t_=COUNT;while(c)if(COUNT-t_>50*PER_MS){stuck++;break;}}while(0)
static void halt(void){SP(4)=2;WAIT(!(SP(4)&1));}
static void ms(u32 n){u32 t=COUNT;while(COUNT-t<n*PER_MS);}

static void video(void){
  for(int i=0;i<320*240;i++)FB[i]=1;
  static const u32 v[14]={0x3202,0x340000,320,2,0,0x3e52239,525,0xc15,0xc150c15,0x6c02ec,0x2501ff,0xe0204,0x200,0x400};
  for(int i=0;i<14;i++)REG(0xa4400000+i*4)=v[i];
}

// 0 when the RSP has stopped, 1 when the time is over. what: 0 waits quietly, 1 reads RDRAM, 2 reads DMEM, all as fast as possible
static int run(u32 pc,int load,u32 limit){
  halt(); WAIT(SP(6));
  SP_PC=pc; SP(4)=1|4|8|0x20|0x80;
  u32 t=COUNT; volatile u32*r=(volatile u32*)0xa0010000; volatile u32*d=(volatile u32*)0xa4000fc0;
  for(;;){
    if(load==1)for(int i=0;i<64;i++)(void)r[i*8];
    if(load==2)for(int i=0;i<64;i++)(void)d[i&15];
    if((SP(4)&1)&&FAULT!=7)return 0;
    if(COUNT-t>limit*PER_MS){halt();return 1;}
  }
}
static void params(void){for(int i=0;i<0x400;i++)DMEM(i)=0;}
static void line(int n,const char*t){cx=0;put('0'+n/10);put('0'+n%10);put(' ');s(t);}
// At most 4 characters
static void num(u32 v){if(v<10000)dec(v);else if(v<1000000){dec(v/1000);put('K');}else{v/=1000000;dec(v>999?999:v);put('M');}}
// Tries, errors, longest wait after an error, verdict. NEVER: the right data did not come at all
// info: the check compares a way of waiting that is known to be too early on the original N64
static int info;
static void result(u32 tries,u32 bad,u32 wait,u32 never,int late){
  cx=13;num(tries);cx=18;num(bad);cx=23;
  if(late)s("time limit");else{num(wait);cx=28;s(never?"NEVER":bad?info?"info":"BAD":tries?"ok":"NONE");}
  put('\n');
}
static u32 ready[4],came,queued;

#define TABLE 0xa0100000
static void table(u32 size){
  for(u32 i=0;i<16;i++)for(u32 o=0;o<size;o+=4)REG(TABLE+i*size+o)=0xa5000000|i<<16|o;
}
static void dma(int n,const char*t,int method,u32 size,int load,u32 rounds){
  line(n,t);table(size);params();
  DMEM(0)=rounds;DMEM(1)=TABLE&0xffffff;DMEM(2)=method;DMEM(3)=size;DMEM(4)=(FAULT==1&&method==0)||(FAULT==8&&method==2);DMEM(5)=0;
  int late=run(PC(rsp_dma),load,9000);
  if(n<=4)ready[n-1]=DMEM(9);
  info=method==2;result(DMEM(13),DMEM(8),DMEM(10),DMEM(11),late);info=0;
}
static void queue(int n){
  line(n,"DMA QUEUE");table(32);params();
  DMEM(0)=50000;DMEM(1)=TABLE&0xffffff;DMEM(4)=FAULT==2;
  int late=run(PC(rsp_queue),0,9000);
  queued=DMEM(10);
  result(DMEM(13),DMEM(8)+DMEM(9),0,0,late);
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
  halt();SP_PC=PC(rsp_take);
  u32 done=0,begin=COUNT;int late=0;
  for(u32 i=1;i<=rounds;i++){
    volatile u32*p=(volatile u32*)(RING+(i&15)*32);
    int f=FAULT==3&&!(i&1023);
    if(f)DMEM(5)=i;
    if(f)for(int k=0;k<2;k++){if(SP(4)&1){SP_PC=PC(rsp_take);SP(4)=1|4|8|0x80;}ms(1);}
    if(how==1){fill((volatile u32*)((u32)p|0x20000000),i);}
    else{CREATE(p);CREATE((u32)p+16);fill(p,i);BACK(p);BACK((u32)p+16);}
    DMEM(5)=i;
    u32 t0=COUNT;
    while(DMEM(6)!=i){
      if(SP(4)&1){SP_PC=PC(rsp_take);SP(4)=1|4|8|0x80;}
      if(COUNT-t0>200*PER_MS){late=1;break;}
    }
    if(FAULT==7)ms(1);
    if(COUNT-begin>10000*PER_MS)late=1;
    if(late)break;
    done++;
  }
  // It stops by itself when no entry comes. A halt from outside can fall between a branch and its delay slot, and
  // then the next start may still take that branch.
  if(!late)WAIT(!(SP(4)&1));
  halt();
  came+=DMEM(12);
  result(done,DMEM(8),DMEM(10),DMEM(11),late);
}

// Only the CPU: is the line in RDRAM as soon as the write-back is done?
static void back(int n,const char*t,int create){
  line(n,t);u32 bad=0,most=0,never=0,done=0,begin=COUNT;int late=0;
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
    if(FAULT==7)ms(1);
    if(COUNT-begin>10000*PER_MS){late=1;break;}
    done++;
  }
  result(done,bad,most,never,late);
}

static void mem(int n){
  line(n,"DMEM BOTH");params();u32 bad=0,i=0;
  DMEM(0)=400000;DMEM(4)=FAULT==5;
  halt();SP_PC=PC(rsp_mem);SP(4)=1|4|8|0x80;
  u32 t=COUNT;int late=0;
  do{i++;DMEM(0x100+(i&31))=i*0x10001;if(DMEM(0x100+(i&31))!=i*0x10001)bad++;
    if(COUNT-t>5000*PER_MS){late=1;SP(4)=2;break;}
  }while(!(SP(4)&1)||FAULT==7);
  result(DMEM(13)+i,DMEM(8)+bad,0,0,late);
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
  result(1,seen,0,0,late);
  cx=3;dec(words*4);s(" BYTES UP TO ");hex(last,6);put('\n');
}

// CPU clock ticks from one picture to the next
static u32 picture(void){
  u32 t[2];
  for(int i=0;i<2;i++){
    u32 a=COUNT;
    while(REG(0xa4400010)>>1<100)if(COUNT-a>100*PER_MS)return 0;
    while(REG(0xa4400010)>>1>=100)if(COUNT-a>100*PER_MS)return 0;
    t[i]=COUNT;
  }
  return t[1]-t[0];
}
static int size(void){
  REG(0xa0000350)=0x11112222;REG(0xa07ffff0)=0x33334444;REG(0xa0000354)=0;
  return REG(0xa07ffff0)==0x33334444&&REG(0xa0000350)==0x11112222?8:4;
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

#ifdef CONSOLE
// Leaves the page and all numbers in cartridge memory as a lab block (docs/lab-block.md of n64-emulab, system 255). The only command
// for the SC64 allows writes to its ROM memory. It touches neither the card nor flash memory.
static void pw(u32 a,u32 v){WAIT(REG(0xa4600010)&3);REG(a)=v;WAIT(REG(0xa4600010)&3);}
static void export_start(void){
  pw(0xbfff0010,0);pw(0xbfff0010,0x5f554e4c);pw(0xbfff0010,0x4f434b5f);
  pw(0xbfff0004,1);pw(0xbfff0008,1);pw(0xbfff0000,0x43);
  u32 t=COUNT;while(REG(0xbfff0000)&0x80000000)if(COUNT-t>500*PER_MS)break;
  pw(0xb27ffff0,0);
}
static void export_end(void){
  static const u8 commit[]=COMMIT;u32 b=0xb2800000;
  u32 c[5]={0,0,0,0,0};
  for(int i=0;i<7;i++){u8 x=commit[i];c[0]|=(u32)(x<='9'?x-'0':x-'a'+10)<<(28-4*i);}
  for(u32 i=0;i<0x500;i+=4)pw(b+i,0);
  pw(b,0x454c4142);pw(b+4,0x00010000);pw(b+8,0xff020003);
  for(int i=0;i<5;i++)pw(b+16+i*4,c[i]);
  pw(b+0x24,commit[7]!=0);pw(b+0x28,0x500);pw(b+0x30,END);
  for(int i=0;i<250;i++)pw(b+0x100+i*4,(u32)page[i*4]<<24|page[i*4+1]<<16|page[i*4+2]<<8|page[i*4+3]);
  pw(0xb27ffff4,0x500);pw(0xb27ffff0,0x45454e44);
}
#endif

void main(void){
  REG(0xa430000c)=0x555;video();
#ifdef CONSOLE
  export_start();
#endif
  s("NES TEST 18  ");s(COMMIT);if(FAULT){s(" FAULT ");dec(FAULT);}put('\n');
  u32 sp=REG(0xa4040010),dp=REG(0xa410000c),mi=REG(0xa4300004);
  dec(size());s("MB SP ");hex(sp,4);s(" DP ");hex(dp,3);s(" MI ");hex(mi,2);s("\nCLOCKS PER PICTURE ");dec(picture());
  s("\n             TRY  BAD  WAIT\n");
  SP(4)=0xaaaaae;halt();WAIT(SP(6));
  // The boot code or the menu may have been halted there as well. A start with nothing but break ends such a branch.
  for(int i=0;i<0x400;i++)IMEM(i)=0xd;
  SP_PC=0;SP(4)=1|4|8|0x80;ms(1);halt();
  // the RSP programs
  for(int i=0;i<0x400;i++)IMEM(i)=_rsp[i];
  dma( 1,"DMA BUSY",0,32,0,100000);
  dma( 2," CPU RAM",0,32,1,100000);
  dma( 3," CPU DMEM",0,32,2,100000);
  dma( 4," 1072 B",0,0x430,1,20000);
  dma( 5,"DMA STAT",1,32,1,100000);
  dma( 6,"DMA LEN",2,32,1,100000);
  queue(7);
  take(8,"ENTRY RUN",0,100000);
  take(9,"ENTRY NEW",2,100000);
  take(10," UNCACHED",1,100000);
  back(11,"WRITEBACK",1);
  back(12," NO CREATE",0);
  mem(13);
  longdma(14);
  s("READY AT ONCE");for(int i=0;i<4;i++){put(' ');num(ready[i]);}
  s("\nREALLY QUEUED ");num(queued);s("  LATE ");num(came);if(stuck){s("  STUCK ");num(stuck);}
  s("\nPHOTO, THEN A STARTS THWAITE");
#ifdef CONSOLE
  export_end();
#endif
  while(pad()&0x8000);
  while(!(pad()&0x8000))ms(20);
  // back to the start of the core
  SP(4)=2;REG(0xa4400000)=0;ms(40);
  REG(0xa0000300+0x5c)=0x4e455354;
  WAIT(REG(0xa4600010)&3);
  REG(0xa4600000)=0x400;REG(0xa4600004)=0x10001000;REG(0xa460000c)=0xfffff;
  for(int i=0;i<20&&REG(0xa4600010)&3;i++)WAIT(REG(0xa4600010)&3);   // about 200 ms, longer than one WAIT
  for(u32 a=0x80000000;a<0x80002000;a+=16)asm volatile(".set push\n.set mips3\ncache 1,0(%0)\n.set pop"::"r"(a));
  for(u32 a=0x80000000;a<0x80004000;a+=32)asm volatile(".set push\n.set mips3\ncache 0,0(%0)\n.set pop"::"r"(a));
  ((void(*)(void))0x80000400)();
}
