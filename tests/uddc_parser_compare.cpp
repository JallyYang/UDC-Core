#include "Vparser_compare.h"
#include "verilated.h"
#include <array>
#include <deque>
#include <fstream>
#include <iostream>
#include <random>
#include <string>
#include <vector>
struct Request {
    std::array<uint32_t,24> data{};
    int mode, package, available, final, id;
};
struct Result {
    std::array<uint32_t,16> samples{};
    int format, decor, size, error, id, package;
    bool operator==(const Result&) const = default;
};
// Write each field at the selected edge, keeping its internal bit order.
static Request layout_request(bool reverse, unsigned format, unsigned pattern = 0) {
    Request request{};
    request.mode = 5;
    request.package = reverse;
    request.available = 96;
    request.final = 1;
    request.id = 12;
    unsigned edge = reverse ? 768 : 0;
    auto field = [&](unsigned length, auto bit_at) {
        if (reverse) edge -= length;
        for (unsigned bit = 0; bit < length; ++bit) {
            unsigned position = edge + bit;
            if (bit_at(bit)) request.data[position / 32] |= uint32_t{1} << (position % 32);
        }
        if (!reverse) edge += length;
    };
    auto value = [&](uint32_t bits, unsigned length) {
        field(length, [=](unsigned bit) { return (bits >> bit) & 1u; });
    };
    value(0, 2);
    value(format, 4);
    value(0, 1);
    if (format == 11) {
        // C0..C2 have zero global widths. C3 uses eight 3-bit pair codes.
        for (unsigned c = 0; c < 4; ++c) value(c == 3, 1);
        value(0, 9);
        unsigned codes = 0;
        unsigned length = 0;
        for (unsigned p = 0; p < 8; ++p) {
            if ((pattern >> p) & 1u) {
                codes |= 1u << (3*p);
                length += p == 7 ? 2 : 4;
            }
        }
        value(codes, 24);
        for (unsigned c = 0; c < 3; ++c) value(0x3feu - c, 10);
        value(3, 2);
        value(0xb61e39ca, length);
        return request;
    }
    if (format == 9 || format == 14) {
        // Global widths 2, 3, 4. Format 9 has 3/3/2 groups with different
        // lengths within each channel. Format 14 leaves window 7 unused.
        value(0, 3);
        for (unsigned c = 0; c < 3; ++c) value(c + 1, format == 9 ? 3 : 5);
        for (unsigned c = 0; c < 3; ++c)
            value(0x12345678u + c, format == 9 ? (c == 2 ? 10 : 11) : 32);
        for (unsigned c = 0; c < 3; ++c) {
            unsigned count = format == 9 ? 15 : (c == 0 ? 5 : 4);
            field(count * (c + 2), [c](unsigned bit) {
                return ((bit * 13 + bit / 7 + c * 5) % 19) < 9;
            });
        }
        return request;
    }
    // Format 8: paired 24-bit channel with a 96-bit group, empty groups
    // and a 72-bit tail, followed by a global 8-bit channel.
    value(1, 1);
    value(0, 1);
    value(0xff0000ff, 32); // widths 24,24,0,0,0,0,24,24
    value(3, 3);           // global width 4
    value(0x8a2345, 24);
    value(0xb6, 8);
    field(168, [](unsigned bit) { return ((bit * 13 + bit / 7) % 19) < 9; });
    field(60, [](unsigned bit) { return ((bit * 7 + bit / 3) % 17) < 8; });
    return request;
}

int main(int argc,char **argv) {
    Verilated::commandArgs(argc,argv);
    if(argc!=2) return 2;
    std::ifstream input(argv[1]);
    std::vector<Request> requests;
    int mode,error,unit_id=0;
    std::string bits,raw;
    while(input>>mode>>bits>>raw>>error) {
        if(mode<1 || mode>5) continue;
        int occupied=mode==1?32:mode==5?96:64;
        for(int package=0;package<2;package++) for(int available=32;available<=occupied;available+=32) {
            Request r{};
            r.mode=mode;r.package=package;r.available=available;r.final=available==occupied;r.id=unit_id%16;
            for(int j=0;j<24;j++) r.data[j]=std::stoul(bits.substr(256-8*(j+1),8),nullptr,16);
            requests.push_back(r);
        }
        unit_id++;
    }
    for (unsigned format : {8u, 9u, 14u}) {
        requests.push_back(layout_request(false, format));
        requests.push_back(layout_request(true, format));
    }
    for (unsigned pattern = 0; pattern < 256; ++pattern) {
        requests.push_back(layout_request(false, 11, pattern));
        requests.push_back(layout_request(true, 11, pattern));
    }
    // Global index 7 is illegal for format 11's 2-bit fourth channel.
    Request bad_index{};
    bad_index.mode = 1;
    bad_index.available = 32;
    bad_index.final = 1;
    bad_index.id = 13;
    bad_index.data[0] = (11u << 2) | (7u << 20);
    requests.push_back(bad_index);
    for(int m : {0,6,15}) { Request r{};r.mode=m;r.available=32;r.final=1;r.id=3;requests.push_back(r); }
    for(int f : {0,15}) { Request r{};r.mode=1;r.available=32;r.final=1;r.data[0]=f<<2;r.id=7;requests.push_back(r); }
    Vparser_compare d;
    std::mt19937 random(57019);
    auto tick=[&]{d.clk=0;d.eval();d.clk=1;d.eval();};
    auto drive=[&](const Request&r){
        d.s_unit_id=r.id;d.s_pkg_id=r.package;d.s_cbmd=r.mode;d.s_available_bytes=r.available;d.s_final=r.final;
        for(int j=0;j<24;j++)d.s_region[j]=r.data[j];
    };
    d.rst_n=0;d.s_valid=0;d.reference_valid=0;d.m_ready=0;tick();tick();d.rst_n=1;
    std::vector<bool> expected_done;
    std::vector<Result> expected_result;
    for(auto&r:requests){
        d.clk=0;drive(r);d.reference_valid=1;d.eval();expected_done.push_back(d.reference_done);
        d.clk=1;d.eval();Result value{};
        value.format=d.reference_fmt;value.decor=d.reference_decor;value.size=d.reference_size;value.error=d.reference_error;value.id=r.id;value.package=r.package;
        for(int j=0;j<16;j++)value.samples[j]=d.reference_samples[j];
        expected_result.push_back(value);
    }
    d.reference_valid=0;
    std::array<std::deque<size_t>,8> outputs;
    std::array<Result,8> held{};
    std::array<bool,8> stalled{};
    std::array<std::array<bool,32>,8> result_sent{};
    std::array<int,8> suppressed{};
    auto read_result=[&](int i){
        Result value{};value.format=(d.m_fmt>>(i*4))&15;value.decor=(d.m_decor>>i)&1;
        value.size=(d.m_size>>(i*7))&127;value.error=(d.m_error>>i)&1;value.id=(d.m_unit_id>>(i*4))&15;value.package=(d.m_pkg_id>>i)&1;
        for(int j=0;j<16;j++)value.samples[j]=d.m_samples[i*16+j];
        return value;
    };
    size_t next=0;
    unsigned accepted=0;
    bool pending=false;
    int idle=0;
    for(int cycle=0;cycle<200000;cycle++){
        d.clk=0;
        if(!pending && next<requests.size() && random()%4){pending=true;accepted=0;}
        if(pending)drive(requests[next]);
        d.s_valid=pending?255u^accepted:0;d.m_ready=random()&255;d.eval();
        for(int i=0;i<8;i++){
            if((d.s_valid&d.s_ready)&(1u<<i)){
                accepted|=1u<<i;
                const Request& request=requests[next];
                int tag=request.id*2+request.package;
                if(expected_done[next]){
                    if(result_sent[i][tag]) suppressed[i]++;
                    else outputs[i].push_back(next);
                    result_sent[i][tag]=true;
                }
                if(request.final) result_sent[i][tag]=false;
            }
            Result value=read_result(i);
            if(stalled[i] && (!(d.m_valid&(1u<<i)) || !(held[i]==value))){std::cerr<<"Unstable parser output\n";return 1;}
            stalled[i]=(d.m_valid&(1u<<i)) && !(d.m_ready&(1u<<i));held[i]=value;
            if((d.m_valid&d.m_ready)&(1u<<i)){
                if(outputs[i].empty()){
                    std::cerr<<"Unexpected parser output mode="<<i<<" cycle="<<cycle<<"\n";
                    return 1;
                }
                size_t request=outputs[i].front();
                if(!(value==expected_result[request])){
                    std::cerr<<"Parser payload mismatch mode="<<i<<" cycle="<<cycle
                             <<" request="<<request<<"\n";
                    const auto& expected=expected_result[request];
                    std::cerr<<"fmt "<<value.format<<"/"<<expected.format
                             <<" size "<<value.size<<"/"<<expected.size
                             <<" error "<<value.error<<"/"<<expected.error
                             <<" unit "<<value.id<<"/"<<expected.id
                             <<" pkg "<<value.package<<"/"<<expected.package
                             <<" decor "<<value.decor<<"/"<<expected.decor
                             <<" samples_equal "<<(value.samples==expected.samples)<<"\n";
                    return 1;
                }
                outputs[i].pop_front();
            }
        }
        if(pending && accepted==255){next++;pending=false;}
        d.clk=1;d.eval();
        bool complete=next==requests.size();
        for(int i=0;i<8;i++)complete&=outputs[i].empty();
        if(complete && ++idle==10)break;
        if(!complete)idle=0;
    }
    if(idle!=10){std::cerr<<"Parser timeout\n";return 1;}
    for(int i=0;i<8;i++)if(suppressed[i]==0){std::cerr<<"No duplicate-prefix coverage\n";return 1;}
    std::cout<<"PASS all 8 parser register combinations: "<<requests.size()<<" snapshots each, prefix suppression/tag reuse, data/error equivalence, gaps and independent backpressure\n";
}
