// Outil DSP : "réchauffe" une piste audio -> moins d'aigu (low-pass) + plus de basses.
// Usage : audiowarm <in.ogg> <out.ogg> [trebleHz=6500] [bassHz=120] [bassBoost=0.45] [gain=0.9]
// Réduit les hautes fréquences agressives et renforce le grave. Sortie OGG.
#include <SFML/Audio.hpp>
#include <vector>
#include <cstdlib>
#include <cmath>

static const double PI = 3.14159265358979323846;

int main(int argc, char** argv) {
    if (argc < 3) return 2;
    sf::SoundBuffer buf;
    if (!buf.loadFromFile(argv[1])) return 1;

    const double trebleHz  = (argc > 3) ? std::atof(argv[3]) : 6500.0;
    const double bassHz    = (argc > 4) ? std::atof(argv[4]) : 120.0;
    const double bassBoost = (argc > 5) ? std::atof(argv[5]) : 0.45;
    const double gain      = (argc > 6) ? std::atof(argv[6]) : 0.9;

    const sf::Int16* src = buf.getSamples();
    std::size_t n = buf.getSampleCount();
    unsigned ch = buf.getChannelCount();
    unsigned rate = buf.getSampleRate();
    if (n == 0 || ch == 0 || rate == 0) return 1;

    // Pôles des filtres passe-bas à un pôle (par canal).
    const double pT = std::exp(-2.0 * PI * trebleHz / rate);
    const double pB = std::exp(-2.0 * PI * bassHz   / rate);
    std::vector<double> lpT(ch, 0.0), lpB(ch, 0.0);

    std::vector<sf::Int16> out(n);
    for (std::size_t i = 0; i < n; ++i) {
        unsigned c = i % ch;
        double x = static_cast<double>(src[i]);
        lpT[c] = (1.0 - pT) * x + pT * lpT[c];   // signal adouci (aigus atténués)
        lpB[c] = (1.0 - pB) * x + pB * lpB[c];   // bande grave
        double y = gain * (lpT[c] + bassBoost * lpB[c]);
        if (y > 32767.0)  y = 32767.0;
        if (y < -32768.0) y = -32768.0;
        out[i] = static_cast<sf::Int16>(std::lround(y));
    }

    sf::SoundBuffer ob;
    if (!ob.loadFromSamples(out.data(), n, ch, rate)) return 3;
    return ob.saveToFile(argv[2]) ? 0 : 4;
}
