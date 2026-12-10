/// राजस्थान के 41 ज़िले (दिसंबर 2024 के बाद)।
/// तहसील और गाँव ऐप में Firestore से आते हैं – जो नहीं है, लोग खुद जोड़ सकते हैं।
class District {
  final String id;
  final String name;
  const District(this.id, this.name);
}

const districts = <District>[
  District('ajmer', 'अजमेर'),
  District('alwar', 'अलवर'),
  District('balotra', 'बालोतरा'),
  District('banswara', 'बांसवाड़ा'),
  District('baran', 'बारां'),
  District('barmer', 'बाड़मेर'),
  District('beawar', 'ब्यावर'),
  District('bharatpur', 'भरतपुर'),
  District('bhilwara', 'भीलवाड़ा'),
  District('bikaner', 'बीकानेर'),
  District('bundi', 'बूंदी'),
  District('chittorgarh', 'चित्तौड़गढ़'),
  District('churu', 'चूरू'),
  District('dausa', 'दौसा'),
  District('deeg', 'डीग'),
  District('dholpur', 'धौलपुर'),
  District('didwana_kuchaman', 'डीडवाना-कुचामन'),
  District('dungarpur', 'डूंगरपुर'),
  District('hanumangarh', 'हनुमानगढ़'),
  District('jaipur', 'जयपुर'),
  District('jaisalmer', 'जैसलमेर'),
  District('jalore', 'जालोर'),
  District('jhalawar', 'झालावाड़'),
  District('jhunjhunu', 'झुंझुनूं'),
  District('jodhpur', 'जोधपुर'),
  District('karauli', 'करौली'),
  District('khairthal_tijara', 'खैरथल-तिजारा'),
  District('kota', 'कोटा'),
  District('kotputli_behror', 'कोटपूतली-बहरोड़'),
  District('nagaur', 'नागौर'),
  District('pali', 'पाली'),
  District('phalodi', 'फलोदी'),
  District('pratapgarh', 'प्रतापगढ़'),
  District('rajsamand', 'राजसमंद'),
  District('salumbar', 'सलूंबर'),
  District('sawai_madhopur', 'सवाई माधोपुर'),
  District('sikar', 'सीकर'),
  District('sirohi', 'सिरोही'),
  District('sri_ganganagar', 'श्रीगंगानगर'),
  District('tonk', 'टोंक'),
  District('udaipur', 'उदयपुर'),
];
