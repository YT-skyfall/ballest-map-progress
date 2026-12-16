[Setting name="Show progress bar"]
bool Enabled = true;
[Setting name="Bar width" min=180 max=500]
float BarWidth = 300;
[Setting name="Vertical offset" min=36 max=240]
float Top = 76;
[Setting name="Show checkpoint marks"]
bool ShowMarks = true;
[Setting name="Debug logging" description="Show route and checkpoint diagnostics in the Plugin Manager console"]
bool Debug = false;

class V {
    double x,y,z;
    V(){x=0;y=0;z=0;}
    V(double a,double b,double c){x=a;y=b;z=c;}
}
V Sub(const V &in a,const V &in b){return V(a.x-b.x,a.y-b.y,a.z-b.z);}
double Dot(const V &in a,const V &in b){return a.x*b.x+a.y*b.y+a.z*b.z;}
double Length(const V &in a){return Math::sqrt(Dot(a,a));}
double Clamp(double n,double lo,double hi){return n<lo?lo:(n>hi?hi:n);}
double Dist(const V &in a,const V &in b){return Length(Sub(a,b));}
UI::Window@ hud;
UI::Window@ trackBack;
UI::Window@ fill;
bool fillWanted=false;
void ShowHud(bool on){
    hud.visible=on;trackBack.visible=on;fill.visible=on&&fillWanted;
}
UI::Text@ value;
UI::Text@ shadow;
array<UI::Rect@> marks;
array<double> markAt;
array<V> route,recorded;
array<double> arc;
array<bool> visited;
string key="", requestedBoard="";
int generation=-1,run=-1,cpLast=-1,falls=-1,respawns=-1,cpSeen=0,logged=-1,loadTries=0,markCursor=0;
double total=0,along=0,display=0,lastLoad=0,recordAt=0,completeAt=-1;
double recordInterval=0.10, lastRouteSearch=0, lostSince=-1, relockAt=-1, relockArc=0;
bool captureStarted=false;
V lastPos;
bool havePos=false,loadRequested=false,recordValid=true,wasComplete=false,hasRoute=false;
bool respawnPending=false;
double checkpointAlong=0;
void Main(){
    @hud=UI::CreateWindow();
    hud.SetPadding(0,0);hud.SetBackground(0,0,0,0);hud.SetBlocksClicks(false);
    hud.SetFont("/Game/UI/Fonts/CocogoosePro.CocogoosePro","Regular");
    @trackBack=UI::CreateWindow();
    trackBack.SetPadding(0,0);trackBack.SetBlocksClicks(false);
    trackBack.SetBackground(0.02f,0.02f,0.02f,0.78f);trackBack.SetCornerRadius(5.5f);trackBack.zOrder=98;
    @fill=UI::CreateWindow();
    fill.SetPadding(0,0);fill.SetBlocksClicks(false);
    fill.SetBackground(0.72f,1.0f,0.0f,1);fill.SetCornerRadius(4.5f);fill.zOrder=99;
    hud.zOrder=100;
    for(int i=0;i<32;i++){
        UI::Rect@ mark=hud.AddRect(0,8,2,9);mark.SetColor(1,1,1,0.85f);mark.visible=false;marks.insertLast(mark);
    }
    @shadow=hud.AddTextAt("0%",17,311,2);shadow.SetColor(0,0,0,0.9f);
    @value=hud.AddTextAt("0%",17,310,0);value.SetColor(1,1,1,1);
    ShowHud(false);
}
void ClearMap(){
    route.resize(0);arc.resize(0);markAt.resize(0);recorded.resize(0);total=0;hasRoute=false;
    run=-1;cpLast=-1;falls=-1;respawns=-1;visited.resize(0);cpSeen=0;
    loadRequested=false;requestedBoard="";loadTries=0;lastLoad=Host::Time()-2; markCursor=0; captureStarted=false; lostSince=-1; relockAt=-1; lastRouteSearch=0;wasComplete=false;completeAt=-1;havePos=false;
    along=0;display=0;logged=-1;recordValid=true;respawnPending=false;checkpointAlong=0;
}
void AddRoute(const V &in p){
    if(route.length()>0){
        double d=Dist(p,route[route.length()-1]);
        if(d<1)return;
        total+=d;
    }
    route.insertLast(p);arc.insertLast(total);
}
bool FinishRoute(){
    if(route.length()<3||total<200){route.resize(0);arc.resize(0);total=0;return false;}
    markAt.resize(0); markCursor=0; lostSince=-1; relockAt=-1;
    hasRoute=true;
    // If a download completes after a checkpoint was reached, anchor the new reference at that checkpoint.
    if(cpLast>=0&&Race::IsActive()){
        checkpointAlong=CheckpointArc(cpLast); along=checkpointAlong;
        display=Clamp(along/total,0,0.99);
    }
    if(Debug)Log::Info("PROGRESS_ROUTE samples="+route.length()+" length="+int(total));
    return true;
}
// Checkpoint positions may arrive late. Process a single marker each frame rather than scanning every marker at once.
void BuildMark(){
    if(!hasRoute||!ShowMarks||markCursor>=Race::CheckpointCount()||markCursor>=32)return;
    double x,y,z;
    int i=markCursor++;
    if(!Race::CheckpointPosition(i,x,y,z))return;
    V p=V(x,y,z);double best=1e30;uint bestI=0;
    for(uint j=0;j<route.length();j++){
        V d=Sub(p,route[j]); double sq=Dot(d,d);if(sq<best){best=sq;bestI=j;}
    }
    if(best<640000&&arc[bestI]>25&&arc[bestI]<total-25)markAt.insertLast(arc[bestI]/total);
}
bool BoardMatches(const string &in board){
    if(board==""||board=="local"||key=="")return false;
    if(key.substr(0,4)=="map:")return board==key.substr(4);
    // Workshop IDs and map names identify a board when another plugin already loaded it.
    array<string>@ parts=key.split(":");
    if(parts.length()<3||parts[0]!="custom"||parts[1]=="local")return false;
    return (parts[1].length()>=8&&board.findFirst(parts[1])>=0)||(parts[2].length()>=8&&board.findFirst(parts[2])>=0);
}
void LoadReference(double now){
    if(hasRoute||key==""||key.substr(0,13)=="custom:local:")return;
    string state=Ghosts::State(), board=Ghosts::Leaderboard();
    if(state=="ready"&&(BoardMatches(board)||(loadRequested&&requestedBoard!=""&&board==requestedBoard))){
        if(Ghosts::Count()>0&&now-lastRouteSearch>2){lastRouteSearch=now;ReadGhost();}
        return;
    }
    // Ghost loading is shared between plugins. Never cancel another plugin's load or replace a board it holds.
    if(state.substr(0,7)=="loading"||board!="")return;
    if(!loadRequested&&loadTries<3&&now-lastLoad>1.0+loadTries*2){
        lastLoad=now;loadTries++;loadRequested=Ghosts::Load("",5);
        if(loadRequested)requestedBoard=Ghosts::Leaderboard();
    }
}
bool ReadGhost(){
    int chosen=-1;
    for(int i=0;i<Ghosts::Count()&&i<8;i++){
        if(Ghosts::SampleCount(i)<3)continue;
        if(chosen<0)chosen=i;
        if(Ghosts::IsOwn(i)){chosen=i;break;}
    }
    if(chosen<0)return false;
    route.resize(0);arc.resize(0);total=0;
    int n=Ghosts::SampleCount(chosen),stride=(n+2199)/2200;if(stride<1)stride=1;
    double t,x,y,z;
    for(int i=0;i<n;i+=stride)if(Ghosts::Sample(chosen,i,t,x,y,z))AddRoute(V(x,y,z));
    if(Ghosts::Sample(chosen,n-1,t,x,y,z))AddRoute(V(x,y,z));
    return FinishRoute();
}
bool ReadSaved(){
    if(Storage::Get("lastTrack","")!=key)return false;
    array<string>@ coords=Storage::Get("lastRoute","").split(";");
    if(coords.length()<3||coords.length()>2202)return false;
    for(uint i=0;i<coords.length();i++){
        array<string>@ xyz=coords[i].split(",");
        if(xyz.length()!=3)continue;
        AddRoute(V(parseFloat(xyz[0]),parseFloat(xyz[1]),parseFloat(xyz[2])));
    }
    return FinishRoute();
}
void SaveRoute(){
    if(hasRoute||!recordValid||!captureStarted||recorded.length()<5)return;
    route.resize(0);arc.resize(0);total=0;
    for(uint i=0;i<recorded.length();i++)AddRoute(recorded[i]);
    if(!FinishRoute())return;
    string outText="";
    for(uint i=0;i<route.length();i++){
        if(i>0)outText+=";";
        outText+=int(route[i].x)+","+int(route[i].y)+","+int(route[i].z);
    }
    Storage::Set("lastRoute",outText);Storage::Set("lastTrack",key);
}
class Match {
    double at,dist,score;
    Match(){at=0;dist=1e30;score=1e30;}
}
uint StartSegment(double lo){
    uint a=0,b=arc.length()-1;
    while(b>a+1){uint m=(a+b)/2;if(arc[m]<lo)a=m;else b=m;}
    return a;
}
Match Closest(const V &in p,double lo,double hi,double bias){
    Match best;best.at=along;
    if(route.length()<2||hi<lo)return best;
    for(uint i=StartSegment(lo);i+1<route.length()&&arc[i]<=hi;i++){
        V a=route[i],b=route[i+1],delta=Sub(b,a),rel=Sub(p,a);
        double len=arc[i+1]-arc[i];
        if(len<1)continue;
        double t=Clamp(Dot(rel,delta)/(len*len),Clamp((lo-arc[i])/len,0,1),Clamp((hi-arc[i])/len,0,1));
        V q=V(a.x+delta.x*t,a.y+delta.y*t,a.z+delta.z*t);
        double at=arc[i]+len*t,d=Dist(p,q),score=d+Math::abs(at-along)*bias;
        if(score<best.score){best.at=at;best.dist=d;best.score=score;}
    }
    return best;
}
double Project(const V &in p,double lo,double hi){
    Match best=Closest(p,lo,hi,0.022);
    return best.dist>850?along:best.at;
}
// On shortcuts and alternate paths, hold the last credible value. Re-lock only after finding an unambiguous
// stretch of the reference for several observations. Crossing or parallel branches must not jump the bar.
double MatchRoute(const V &in p,double span,double now){
    Match nearby=Closest(p,Clamp(along-span,0,total),Clamp(along+span,0,total),0.022);
    if(nearby.dist<500){
        lostSince=-1;relockAt=-1;return nearby.at;
    }
    if(lostSince<0)lostSince=now;
    if(now-lostSince<0.35||now-lastRouteSearch<0.25)return along;
    lastRouteSearch=now;
    double floor=cpLast>=0?Clamp(checkpointAlong-500,0,total):0;
    Match candidate=Closest(p,floor,total,0);
    if(candidate.dist>220){relockAt=-1;return along;}
    // A second segment far away along the route but close in world space indicates a crossing/stacked line.
    double gap=1000;
    Match before,after;
    if(candidate.at-gap>floor)before=Closest(p,floor,candidate.at-gap,0);
    if(candidate.at+gap<total)after=Closest(p,candidate.at+gap,total,0);
    if(before.dist<candidate.dist+120||after.dist<candidate.dist+120){relockAt=-1;return along;}
    if(relockAt<0||Math::abs(candidate.at-relockArc)>3000){relockAt=now;relockArc=candidate.at;return along;}
    relockArc=candidate.at;
    if(now-relockAt<0.35)return along;
    lostSince=-1;relockAt=-1;
    if(Debug)Log::Info("PROGRESS_RELOCK "+int(100*candidate.at/total));
    return candidate.at;
}
double CheckpointArc(int cp){
    if(cp<0)return 0;
    double x,y,z;
    if(!Race::CheckpointPosition(cp,x,y,z))return along;
    V p=V(x,y,z);double best=1e30,result=along;
    for(uint i=0;i<route.length();i++){
        double d=Dist(p,route[i])+Math::abs(arc[i]-along)*0.025;
        if(d<best){best=d;result=arc[i];}
    }
    return best<1200?result:along;
}
void ResetRun(int id){
    run=id;along=0;display=0;havePos=false;recorded.resize(0);recordAt=0;recordInterval=0.10;captureStarted=false;recordValid=true;cpSeen=0;lostSince=-1;relockAt=-1;
    visited.resize(0);visited.resize(Race::CheckpointCount());
    cpLast=-1;falls=Race::Falls();respawns=Race::Respawns();logged=-1;respawnPending=false;checkpointAlong=0;
    if(Debug)Log::Info("PROGRESS_RUN "+id);
}
void Render(double progress,string text,bool routeMode){
    float w,h;if(!UI::ScreenSize(w,h))return;
    float width=BarWidth;if(width>w*0.45f)width=w*0.45f;
    float y=Top;if(y>h*0.35f)y=h*0.35f;
    float x=(w-width-62)*0.5f;
    hud.SetRect(x,y,width+62,26);
    trackBack.SetRect(x,y+7,width,11);
    float filled=float((width-2)*Clamp(progress,0,1));
    fillWanted=filled>0;
    // Keep the rounded capsule geometry stable even at the first few pixels.
    fill.SetRect(x+1,y+8,filled<9?9:filled,9);
    value.SetPosition(width+9,0);shadow.SetPosition(width+10,2);
    value.text=text;shadow.text=text;
    for(uint i=0;i<marks.length();i++){
        bool visible=ShowMarks&&routeMode&&i<markAt.length();
        marks[i].visible=visible;
        if(visible)marks[i].SetRect(float(markAt[i]*(width-12))+5,9,2,7);
    }
}
void Update(float dt){
    if(!Enabled||!Race::OnTrack()||Editor::IsOpen()||Replay::IsActive()){
        ShowHud(false);
        if(key!=""){key="";ClearMap();}
        return;
    }
    string k=Race::TrackKey();int g=Host::MapNumber();
    if(k!=key||g!=generation){
        ClearMap();key=k;generation=g;
        ReadSaved();
    }
    double now=Host::Time();
    LoadReference(now);
    BuildMark();
    bool active=Race::IsActive();bool complete=Race::IsComplete();
    // A dead pawn has no run id (-1). Never discard a valid attempt until a fresh nonnegative serial appears.
    int id=Race::RunId();
    if(active&&id>=0&&run!=id)ResetRun(id);
    if(complete&&!wasComplete){completeAt=now;SaveRoute();if(Debug)Log::Info("PROGRESS_FINISH 100");}
    wasComplete=complete;
    if(active&&!Race::IsPaused()&&run>=0){
        int cp=Race::CurrentCheckpoint();
        if(visited.length()<uint(Race::CheckpointCount()))visited.resize(Race::CheckpointCount());
        if(cp>=0&&uint(cp)<visited.length()&&!visited[cp]){visited[cp]=true;cpSeen++;}
        int f=Race::Falls(),r=Race::Respawns();
        bool fault=f>falls||r>respawns;
        // During a fall the pawn may vanish while the race remains running. Preserve the last activated checkpoint.
        if(fault||id<0){
            recordValid=false;
            if(!respawnPending){
                respawnPending=true;
                if(cp>=0&&cpLast<0){cpLast=cp;checkpointAlong=hasRoute?CheckpointArc(cp):0;}
                if(hasRoute){along=cpLast>=0?checkpointAlong:0;display=Clamp(along/total,0,0.99);}
                havePos=false;lostSince=-1;relockAt=-1;
                if(Debug)Log::Info("PROGRESS_RESPAWN_PENDING cp="+cpLast+" pct="+int(display*100));
            }
        }
        falls=f;respawns=r;
        double x,y,z;
        if(id>=0&&Race::BallPosition(x,y,z)){
            V p=V(x,y,z);
            bool reset=respawnPending;
            if(reset){
                // Re-anchor to the actual spawned ball, only within the saved checkpoint's route neighborhood.
                if(hasRoute){
                    if(cp>=0&&cpLast!=cp){cpLast=cp;checkpointAlong=CheckpointArc(cp);}
                    along=cpLast>=0?checkpointAlong:0;
                    if(cpLast>=0)along=Project(p,Clamp(along-1500,0,total),Clamp(along+1500,0,total));
                    display=Clamp(along/total,0,0.99);
                }
                respawnPending=false;havePos=false;lostSince=-1;relockAt=-1;
                if(Debug)Log::Info("PROGRESS_RESPAWN_RESTORED cp="+cpLast+" pct="+int(display*100));
            }
            if(!hasRoute&&recordValid&&now>=recordAt){
                if(!captureStarted){
                    // Enabling the plugin mid-run must not save an incomplete route.
                    double elapsed=Runs::Elapsed();
                    if(elapsed>=0){captureStarted=true;if(elapsed>2.0)recordValid=false;}
                }
                if(recordValid&&captureStarted){
                    if(recorded.length()>=2200){
                        uint n=recorded.length()/2;
                        for(uint i=0;i<n;i++)recorded[i]=recorded[i*2];
                        recorded.resize(n);recordInterval*=2;
                    }
                    if(recorded.length()==0||Dist(p,recorded[recorded.length()-1])>15)recorded.insertLast(p);
                    recordAt=now+recordInterval;
                }
            }
            if(hasRoute){
                double movement=havePos?Dist(p,lastPos):0;
                double span=Clamp(movement*2.8+35,35,1700);
                if(!havePos)span=400;
                along=MatchRoute(p,span,now);
                double target=Clamp(along/total,0,0.99);
                if(reset)display=target;
                else display+= (target-display)*Clamp(double(dt)*12,0,1);
                int pct=int(display*100);
                if(Debug&&pct/10!=logged){logged=pct/10;Log::Info("PROGRESS_VALUE "+pct);}
            }
            // Sample the activated checkpoint only once and only while a real pawn is present.
            if(cp>=0&&cp!=cpLast){
                cpLast=cp;
                if(hasRoute){
                    double near=CheckpointArc(cp);
                    checkpointAlong=near>0?near:along;
                    if(checkpointAlong<along-2200||checkpointAlong>along+2200)checkpointAlong=along;
                }
                if(Debug)Log::Info("PROGRESS_CHECKPOINT cp="+cpLast+" pct="+(hasRoute?int(100*checkpointAlong/total):0));
            }
            lastPos=p;havePos=true;
        }
    }
    bool inFinish=complete&&completeAt>=0&&now-completeAt<2.0;
    bool show=Enabled&&!Plugins::ManagerShown()&&!Race::IsPaused()&&(active||inFinish);
    int count=Race::CheckpointCount();
    if(inFinish){Render(1,"100%",hasRoute);}
    else if(hasRoute){
        int pct=int(Clamp(display*100,0,99));
        Render(display,pct+"%",true);
    }else if(count>0){
        Render(double(cpSeen)/(count+1),cpSeen+"/"+(count+1),false);
    }else show=false;
    ShowHud(show);
}

